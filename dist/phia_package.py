import zipfile, os, shutil, re
from pathlib import Path
base=Path.home()/'workspace'
dist=base/'phi3d-client/dist'
# Public README for the zip; the dev log stays in README.md.
readme=(base/'phi3d-client/README_public.md').read_bytes()
# Flash/NotFlash samples: shipped as .sample so extracting over an
# existing install never overwrites the user's own .ini files.
samples={n: (base/'phi3d-client/Config'/n).read_bytes()
         for n in ('FlashRegexp.ini.sample','NotFlashRegexp.ini.sample','QuestMemoRegexp.ini.sample')}
# Pre-recorded BGM: substitute Ogg for every bundled .mid and
# drop the MIDI files themselves (no realtime MIDI in PHIA).
bgm_ogg={p.stem.lower(): p for p in (dist/'bgm_ogg').glob('*.ogg')}
bgm_manifest=dist/'bgm_ogg/manifest.json'
def hajime(old, enc):
    text=old.decode(enc)
    text=re.sub(r'v0\.\d+\.\d+','v0.3.1',text)
    text=text.replace('俯角40度','俯角45度')
    # Quality stages removed 2026-12-29 (on-demand redraw).
    text=text.replace('（画質「低」では従来の2コマ切替。初回は裏で生成するので、しばらくすると滑らかになります）','（初回は裏で生成するので、しばらくすると滑らかになります）')
    text=text.replace('低スペックPCでは表示メニューの画質設定（自動・高・中・低）を中・低にしてください、','画面は必要なときだけ描き直すので画質設定はありません。')
    text=text.replace('低スペックPCでは表示メニューの画質設定（自動・高・低）を低にしてください','画面は必要なときだけ描き直すので画質設定はありません')
    text=text.replace('左上にオートマッピング、右上にCommand Pallet','右上にオートマッピング、その下にCommand Pallet')
    text=text.replace('省力描画（既定・低スペック向け）は必要なときだけ描き直し、フル描画（高性能PC向け）は毎フレーム全画面を描画します。','フル描画（既定・高性能PC向け）は毎フレーム全画面を描画し、省力描画（低スペック向け）は必要なときだけ描き直します。')
    if 'フル描画' not in text:
        text=text.replace('画面は必要なときだけ描き直すので画質設定はありません。','描画モードは表示メニューで切り替えられます。フル描画（既定・高性能PC向け）は毎フレーム全画面を描画し、省力描画（低スペック向け）は必要なときだけ描き直します。画質はどちらのモードでも同じです。')
        text=text.replace('画面は必要なときだけ描き直すので画質設定はありません','描画モードは表示メニューで切り替えられます。フル描画（既定・高性能PC向け）は毎フレーム全画面を描画し、省力描画（低スペック向け）は必要なときだけ描き直します。画質はどちらのモードでも同じです')
    if '補完アニメーション' not in text:
        text=text.replace('HD-2D表示（空気感を足す表示）が既定ONで、表示メニューでON/OFFできます。','HD-2D表示（空気感を足す表示）が既定ONで、表示メニューでON/OFFできます。キャラの歩行は補完アニメーションでヌルヌル動きます（画質「低」では従来の2コマ切替。初回は裏で生成するので、しばらくすると滑らかになります）。',1)
    if 'HD-2D表示' not in text:
        text=text.replace('俯角45度','俯角45度。HD-2D表示（空気感を足す表示）が既定ONで、表示メニューでON/OFFできます。低スペックPCでは表示メニューの画質設定（自動・高・低）を低にしてください',1)
    if 'Operation not permitted' not in text:
        text=text.replace('xattr -cr PHIA.app','xattr -cr PHIA.app\n（全ファイル Operation not permitted になる場合は、展開先がダウンロード／デスクトップ等の保護フォルダや読み取り専用ボリュームの可能性があります。PHIAフォルダごとホームフォルダ直下など書き込みできる場所へ移してから実行するか、システム設定の「プライバシーとセキュリティ」から開いてください）')
    if 'ログ・チャット窓の不透明度' not in text:
        if not text.endswith('\n'): text+='\n'
        text+='ログの色を見やすくしました (地 #171b23、青・赤など暗い色だけ明るく)。ログ・チャット窓の不透明度は「表示」→「フォント・アイコンのサイズ...」で 30〜100% (既定 85%) に変更できます。\n'
    # Drop the previous version note (the version regex above rewrites
    # its prefix too) and append this version's note.
    # Drop prior-version notes (regex above rewrites e.g. the
    # v0.2.15 log-filename note -> v0.3.1: ログファイル名...)
    # and any existing v0.3.1/v0.3.0 note, so re-packaging never duplicates.
    text='\n'.join(l for l in text.split('\n') if not (l.startswith('v0.3.1: クエストメモ') or l.startswith('v0.3.0: クエストメモ') or l.startswith('v0.3.1: Philly差分対応') or l.startswith('v0.3.0: Philly差分対応') or l.startswith('v0.3.1: 発言後') or l.startswith('v0.3.0: 発言後') or l.startswith('v0.3.1: FlashRegexp') or l.startswith('v0.3.0: FlashRegexp') or l.startswith('v0.3.1: Enter') or l.startswith('v0.3.0: Enter') or l.startswith('v0.3.1: 窓が前面') or l.startswith('v0.3.0: 窓が前面') or l.startswith('v0.3.1: 音声URL') or l.startswith('v0.3.0: 音声URL') or l.startswith('v0.3.1: ログファイル名') or l.startswith('v0.3.0: ログファイル名') or l.startswith('v0.2.16:') or l.startswith('v0.2.15:') or l.startswith('v0.2.14:') or l.startswith('v0.2.13:') or l.startswith('v0.2.12:')))
    if not text.endswith('\n'): text+='\n'
    text+='v0.3.1: クエストメモを追加しました。TALK の隣の専用丸アイコンボタン「クエストメモ」（巻物＋!、ドラッグで移動可・位置保存、Alt+Q、ツールメニューにもあり、候補件数バッジ付き）で開く手帳で、ログを右クリックして「クエストメモに追加」したり、手書きで記録したりできます。キャラの実質的な会話行は候補として認識し、DM文はアイテム出現・募集／受付等の案内・目的提示・強い依頼＋手がかり等の内容ゲートを通った時だけ候補にします（看板・プレイヤー発言・ダメージ／戦闘／システム文・ただのDM文は対象外で、短時間に流れた同話者の続き行やアイテム出現行は同じ候補にまとまります）。NPC会話の候補だけ画面下で「クエストメモに入れますか？」と確認します（入れる／入れない／後で。DM由来の候補はポップアップを出さず候補件数バッジと窓に静かに溜まります。英字の名前は基本プレイヤーとして扱い、既知NPC・配置オブジェやNPC会話形式でNPCと分かる場合だけ対象にします）。ピン留めした1件は「今の目的」として画面上部に1行表示されます。窓では自分の発言文面を追加登録したり、語句をユーザー辞書へ追加したりでき、候補の採用・却下から話し手と言い回しを学習します。Config/QuestMemoRegexp.ini（見本 QuestMemoRegexp.ini.sample を .ini へコピーして編集）に書いた正規表現は、既定の依頼辞書に加算されます（上書きではありません）。保存はキャラ×世界で QuestMemo/ フォルダに入ります。あわせて、ログファイル名はキャラフォルダ名_日付です（01_Test.chara なら 01_Test_20270102.log。同名キャラを複数フォルダで使ってもログが混ざりません）。\n'
    if enc=='cp932':
        return text.replace('\r\n','\n').replace('\n','\r\n').encode('cp932')
    return text.encode('utf-8')

# Guard: Godot macOS export can rarely produce a truncated fat binary
# (arm64 slice cut off) which macOS refuses to open. Abort packaging then.
import struct as _struct
_mac_bin=dist/'PHIA.app/Contents/MacOS/PHIA'
if _mac_bin.exists():
    _data=_mac_bin.read_bytes()
    _magic,_n=_struct.unpack('>II',_data[:8])
    assert _magic==0xcafebabe, 'mac binary is not fat'
    _off=8
    for _i in range(_n):
        _cpu,_sub,_offset,_size,_align=_struct.unpack('>IIIII',_data[_off:_off+20]); _off+=20
        if _offset+_size>len(_data):
            raise SystemExit(f'TRUNCATED mac fat binary: slice {_cpu:#x} end {_offset+_size} > file {len(_data)}; re-export macOS')
    print('mac fat check OK', len(_data))

jobs={
 'PHIA-Windows.zip': ('cp932', {'PHIA.exe': dist/'PHIA.exe','PHIA.pck': dist/'PHIA.pck'}),
 'PHIA-Linux.zip': ('utf-8', {'PHIA': dist/'PHIA'}),
 'PHIA-macOS.zip': ('utf-8', {}),
}
for p in (dist/'PHIA.app').rglob('*'):
    if p.is_file():
        jobs['PHIA-macOS.zip'][1][str(p.relative_to(dist))]=p
for name,(enc,repl) in jobs.items():
    src=base/'your_files'/name
    tmp=dist/(name+'.new')
    zin=zipfile.ZipFile(src)
    with zipfile.ZipFile(tmp,'w',zipfile.ZIP_DEFLATED,compresslevel=6) as zout:
        seen=set()
        for info in zin.infolist():
            if info.filename.lower().startswith('sound/bgm/') and info.filename.lower().endswith(('.mid','.midi')):
                stem=Path(info.filename).stem
                ogg=bgm_ogg.get(stem.lower())
                if ogg is None:
                    raise SystemExit('missing rendered BGM: '+info.filename)
                ni=zipfile.ZipInfo('sound/bgm/'+stem+'.ogg', date_time=info.date_time)
                ni.compress_type=zipfile.ZIP_STORED
                ni.external_attr=(0o100644)<<16
                ni.create_system=3
                zout.writestr(ni, ogg.read_bytes())
                continue
            if info.filename in repl:
                data=repl[info.filename].read_bytes(); seen.add(info.filename)
            elif info.filename=='README.md':
                data=readme
            elif info.filename.startswith('Config/') and info.filename[7:] in samples:
                data=samples[info.filename[7:]]
            elif info.filename=='はじめに.txt':
                data=hajime(zin.read(info.filename),enc)
            else:
                data=zin.read(info.filename)
            ni=zipfile.ZipInfo(info.filename, date_time=info.date_time)
            ni.compress_type=zipfile.ZIP_DEFLATED
            if info.filename.endswith('/'):
                ni.external_attr=(0o40755)<<16
            elif info.filename in ('PHIA','PHIA.exe','PHIA.app/Contents/MacOS/PHIA') or (info.external_attr>>16) & 0o111:
                ni.external_attr=(0o100755)<<16
            else:
                ni.external_attr=(0o100644)<<16
            ni.create_system=3
            zout.writestr(ni,data)
        if bgm_manifest.exists() and 'sound/bgm/manifest.json' not in zin.namelist():
            ni=zipfile.ZipInfo('sound/bgm/manifest.json')
            ni.compress_type=zipfile.ZIP_DEFLATED
            ni.external_attr=(0o100644)<<16
            ni.create_system=3
            zout.writestr(ni, bgm_manifest.read_bytes())
        for fn,data in samples.items():
            if 'Config/'+fn not in zin.namelist():
                ni=zipfile.ZipInfo('Config/'+fn)
                ni.compress_type=zipfile.ZIP_DEFLATED
                ni.external_attr=(0o100644)<<16
                ni.create_system=3
                zout.writestr(ni,data)
        for fn,path in repl.items():
            if fn not in seen:
                ni=zipfile.ZipInfo(fn)
                ni.compress_type=zipfile.ZIP_DEFLATED
                ni.external_attr=((0o100755) if os.access(path,os.X_OK) else (0o100644))<<16
                ni.create_system=3
                zout.writestr(ni,path.read_bytes())
    zin.close()
    shutil.move(str(tmp),str(src))
    z=zipfile.ZipFile(src)
    print(name, len(z.namelist()), src.stat().st_size)
    print(' bad',[n for n in z.namelist() if n.endswith(('phi.cd','phi.sav','phi.qst'))])
    print(' samples',[n for n in z.namelist() if n.endswith('.ini.sample')])
    jp=[i for i in z.infolist() if any(ord(c)>127 for c in i.filename)]
    print(' jp',len(jp),'utf8',sum(1 for i in jp if i.flag_bits & 0x800))
