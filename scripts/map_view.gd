class_name MapView
extends Control
## PHIAでは3D表示が本体だが、マップチップ確認ウインドウが
## NeoPHIと同じセル寸法・番号対応を使うための定数置き場。

const CHIP_SIZE := 32
const CHIP_HEIGHT := 48
const MAP_TOP := CHIP_HEIGHT - CHIP_SIZE
const CHIP_COUNT := 32
const CHIPS_PER_ROW := 16

const CHIP_BYTE_TO_INDEX := {
	0x20: [0], 0x3A: [1], 0x2B: [2], 0x54: [1, 3], 0x5F: [4],
	0x6F: [5], 0x40: [6], 0x23: [7], 0x48: [8], 0x49: [9],
	0x3D: [10], 0x5B: [11], 0x7B: [12], 0x7C: [13], 0x78: [14],
	0x25: [15], 0x2F: [16], 0x3E: [17], 0x3F: [31], 0x73: [0],
}
