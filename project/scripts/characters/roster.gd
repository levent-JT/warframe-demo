extends RefCounted

const NAMES := {
	"keqing":"刻晴", "nahida":"纳西妲", "furina":"芙宁娜",
	"raiden":"雷电将军", "hutao":"胡桃", "aha":"阿哈",
	"firefly":"流萤", "kafka":"卡芙卡", "acheron":"黄泉"
}
const CUSTOM := {}

const ACCENT := {
	"keqing":Color("bd97ed"), "nahida":Color("b0de61"), "furina":Color("58b4ff"),
	"raiden":Color("9f74ff"), "hutao":Color("ff5a52"), "aha":Color("ff3858"),
	"firefly":Color("6be8cf"), "kafka":Color("d65a96"), "acheron":Color("8e6cff")
}

static func source(id: String) -> String:
	return id
