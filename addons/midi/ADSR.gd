##
## AudioStreamPlayer with ADSR + Linked by あるる（きのもと 結衣） @arlez80
##
## MIT License
##

class_name AudioStreamPlayerADSR

extends AudioStreamPlayer

## 先頭空白秒数
const gap_second:float = 1024.0 / 44100.0
## ステレオバス名（左）
const stereo_bus_name_left:String = "arlez80_GMP_CHANNEL_BUS%d_L"
## ステレオバス名（右）
const stereo_bus_name_right:String = "arlez80_GMP_CHANNEL_BUS%d_R"

## 発音チャンネル
var channel_number:int = -1
## 発音キーナンバー
var key_number:int = -1
## Hold 1
var hold:bool = false
## リリース中？
var releasing:bool = false
## リリース要求
var request_release:bool = false
## リリース開始ズラし
var request_release_second:float = 0.0
## PHIA: absolute release deadline (usec), 0 = none
var request_release_deadline_usec:int = 0
## 楽器情報
var instrument:Bank.Instrument = null

## ベロシティ
var velocity:int = 0
## ピッチベンド
var pitch_bend:float = 0.0
## ピッチベンド幅
var pitch_bend_sensitivity:float = 12.0
## モジュレーション
var modulation:float = 0.0
## モジュレーション幅
var modulation_sensitivity:float = 0.5
## ベースピッチ
var base_pitch:float = 0.0

## ADSRタイマー
var timer:float = 0.0
## 使用時間
var using_timer:float = 0.0
## リンク先の音色
@onready var linked:AudioStreamPlayer = $Linked
## リンク先ベースピッチ
var linked_base_pitch:float = 0.0

## 同時発音数
var polyphony_count:float = 1.0

## 現在のADSRボリューム
var current_volume_db:float = 0.0
## PHIA: envelope lead for slow-attack instruments (see note_play)
var envelope_lead_second:float = 0.0
## 自動リリースモード？
var auto_release_mode:bool = false

## 強制アップデート
var force_update:bool = false

## LinkedSampleを使用中
var is_check_using_linked:bool
## ステレオサンプル（左右分離が必要か）
var is_stereo_sample:bool = false

## ADSステート
@onready var ads_state:Array[Bank.VolumeState] = [
	Bank.VolumeState.new( 0.0, 0.0 ),
	Bank.VolumeState.new( 0.2, -80.0 )
	# { "time": 0.2, "jump_to": 0.0 },	# not implemented
]
## Rステート
@onready var release_state:Array[Bank.VolumeState] = [
	Bank.VolumeState.new( 0.0, 0.0 ),
	Bank.VolumeState.new( 0.01, -80.0 )
	# { "time": 0.2, "jump_to": 0.0 },	# not implemented
]

## 準備
func _ready( ) -> void:
	self.stop( )

## Linkedサウンドを使用しているか？
## @return	使用している場合true
func _check_using_linked( ) -> bool:
	return self.instrument != null and 2 <= len( self.instrument.array_stream )

## 楽器を変更
## @param	_instrument	楽器
func set_instrument( _instrument:Bank.Instrument ) -> void:
	if self.instrument == _instrument:
		return

	self.instrument = _instrument
	self.base_pitch = _instrument.array_base_pitch[0]
	self.stream = _instrument.array_stream[0]
	self.ads_state = _instrument.ads_state
	self.release_state = _instrument.release_state
	self.is_stereo_sample = _instrument.is_stereo_sample

	self.is_check_using_linked = self._check_using_linked( )
	if not self.is_check_using_linked and self.linked != null:
		self.linked.stop( )
	if self.is_check_using_linked:
		self.linked_base_pitch = _instrument.array_base_pitch[1]
		self.linked.stream = _instrument.array_stream[1]

## 再生
## @param	from_position	再生位置
func note_play( from_position:float = 0.0, start_delay:float = 0.0 ) -> void:
	self.releasing = false
	self.request_release = false
	self.request_release_deadline_usec = 0
	# PHIA: notes are dispatched ahead of their musical time and
	# start inside the sample's head silence, so a heavy 3D frame
	# cannot push the audible onset late.  The envelope clock
	# starts negative by the same delay.
	self.timer = -start_delay
	self.using_timer = -start_delay
	self.pitch_scale = 1.0
	self.linked.pitch_scale = 1.0

	# ステレオサンプルであれば、L/Rバスを分ける
	if self.is_stereo_sample and self.is_check_using_linked and self.channel_number >= 0:
		self.bus = self.stereo_bus_name_left % self.channel_number
		self.linked.bus = self.stereo_bus_name_right % self.channel_number
	else:
		self.linked.bus = self.bus

	# PHIA: slow-attack instruments start at -144dB, so even
	# without a volume gate a main-thread stall spanning the
	# onset would leave the voice silent until the next tick.
	# Run the attack/decay envelope a little ahead (half the
	# attack, at most 50ms) and carry that volume from
	# dispatch; the head silence keeps it inaudible until the
	# musical onset, and the curve is continuous from there.
	self.envelope_lead_second = 0.0
	if self.ads_state.size( ) > 1 and self.ads_state[0].volume_db < -20.0:
		self.envelope_lead_second = minf( self.ads_state[1].time * 0.5, 0.05 )
	self.current_volume_db = self.ads_state[0].volume_db
	self._update_volume( )

	var from_position_skip_silence:float = from_position + Bank.head_silent_second
	var mix_delay:float = clampf( self.gap_second - AudioServer.get_time_to_next_mix( ), 0.0, self.gap_second )
	var own_from_position:float = from_position_skip_silence - ( start_delay + mix_delay ) * pow( 2.0, self.base_pitch )
	super.play( maxf( 0.0, own_from_position ) )
	if not self.is_check_using_linked and self.linked != null:
		self.linked.stop( )
	if self.is_check_using_linked:
		var linked_from_position:float = from_position_skip_silence - ( start_delay + mix_delay ) * pow( 2.0, self.linked_base_pitch )
		self.linked.play( maxf( 0.0, linked_from_position ) )

	self.force_update = true
	self._update_adsr( 0.0 )
	self.force_update = false

## 停止
func note_stop( ) -> void:
	self.request_release = false
	self.request_release_deadline_usec = 0
	super.stop( )
	if self.linked != null:
		self.linked.stop( )
	self.hold = false

## リリース開始
func start_release( delay:float = 0.0 ) -> void:
	self.request_release_second = delay + self.gap_second - maxf( AudioServer.get_time_to_next_mix( ), 0.0 )
	# PHIA: absolute deadline, not a countdown decremented by
	# tick delta.  While fast-moving, heavy frames stall the
	# tick and then burst with near-zero deltas, so a countdown
	# stretched the release far past the note-off (long tone).
	self.request_release_deadline_usec = Time.get_ticks_usec( ) + int( maxf( self.request_release_second, 0.0 ) * 1000000.0 )
	self.request_release = true

## ADSR制御
## @param	delta	前回からの差分秒数 sec
func _update_adsr( delta:float ) -> void:
	if ( not self.playing ) and ( not self.force_update ):
		if self.linked != null and self.linked.playing:
			self.linked.stop( )
		return

	self.timer += delta
	self.using_timer += delta

	# ADSR選択
	var use_state:Array[Bank.VolumeState] = self.ads_state
	if self.releasing:
		use_state = self.release_state

	# PHIA: a scheduled note starts inside the sample's head
	# silence with a negative timer.  Evaluate the envelope at
	# time 0 there, never extrapolate it backwards: the old
	# extrapolation (plus an explicit -80dB gate while
	# timer < 0) muted the voice until a main-thread tick
	# opened it, so a heavy 3D frame spanning the onset ate
	# the attack and the note sounded cut / late (2026-12-23
	# live report).  The head silence itself is silent, so the
	# voice can carry its onset volume from dispatch and the
	# audio thread sounds it on time even while the main
	# thread is stalled fast-moving.
	var env_timer:float = maxf( self.timer, 0.0 ) \
			+ ( 0.0 if self.releasing else self.envelope_lead_second )
	var all_states:int = use_state.size( )
	var last_state:int = all_states - 1
	if use_state[last_state].time <= env_timer:
		self.current_volume_db = use_state[last_state].volume_db
		if self.releasing: self.note_stop( )
		if self.auto_release_mode and self.timer >= 0.0: self.request_release = true
	else:
		for state_number in range( 1, all_states ):
			var state:Bank.VolumeState = use_state[state_number]
			if env_timer < state.time:
				var pre_state:Bank.VolumeState = use_state[state_number-1]
				var t:float = 1.0 - ( state.time - env_timer ) / ( state.time - pre_state.time )
				if not self.releasing and all_states > 2 and ( state_number == 1 or state_number == 2 ):
					self.current_volume_db = linear_to_db( lerpf( db_to_linear( pre_state.volume_db ), db_to_linear( state.volume_db ), t ) )
				else:
					self.current_volume_db = lerpf( pre_state.volume_db, state.volume_db, t )
				break

	var synthed_pitch_bend:float = self.pitch_bend * self.pitch_bend_sensitivity / 12.0
	var synthed_modulation:float = sin( self.using_timer * 32.0 ) * ( self.modulation * self.modulation_sensitivity / 12.0 )
	self.pitch_scale = pow( 2.0, self.base_pitch + synthed_modulation + synthed_pitch_bend )
	if self.is_check_using_linked:
		self.linked.pitch_scale = pow( 2.0, self.linked_base_pitch + synthed_modulation + synthed_pitch_bend )

	self._update_volume( )

	if self.request_release and not self.releasing:
		# PHIA: release countdown always runs, even under the hold
		# pedal.  Pausing it while held made the note ring on for
		# the whole remaining delay after pedal-up (stuck note,
		# 2026-12-23 video: one pitch sustained ~2.7s).
		self.request_release_second -= delta
		var due:bool = self.request_release_second <= 0.0 or ( self.request_release_deadline_usec > 0 and Time.get_ticks_usec( ) >= self.request_release_deadline_usec )
		if due and self.timer >= 0.0 and not self.hold:
			self.releasing = true
			self.current_volume_db = self.release_state[0].volume_db
			self.timer = 0.0

## 音量を更新
func _update_volume( ) -> void:
	# PHIA: no volume gate while timer < 0 (scheduled head
	# silence).  The samples there are silent; gating the
	# volume on a main-thread tick muted attacks whenever a
	# heavy frame spanned the onset.
	var v:float = self.current_volume_db + linear_to_db( float( self.velocity ) / 127.0 )# + self.instrument.volume_db

	if self.is_check_using_linked:
		v = maxf( -80.0, linear_to_db( db_to_linear( v ) / self.polyphony_count / 2.0 ) )
		self.volume_db = v
		self.linked.volume_db = v
	else:
		v = maxf( -80.0, linear_to_db( db_to_linear( v ) / self.polyphony_count ) )
		self.volume_db = v
