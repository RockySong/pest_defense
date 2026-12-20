extends RefCounted

# Stable identifiers are shared by saves, effects and the selection screen.
const CARDS={
	"cool":{"name":"冷却大师","group":"通用","stat":"+20%","text":"提升四座炮塔的散热速度。\n切塔后仍然生效。","color":"5ee9ed"},
	"burst":{"name":"密集破片","group":"35 mm 机炮","stat":"+25%","text":"破片半径从 5.4 增至 6.75。\n瞄准粉圈之间的空隙。","color":"47edff"},
	"pierce":{"name":"穿甲弹芯","group":"88 mm 加农炮","stat":"+25%","text":"直击伤害提高 25%。\n爆炸半径缩小 20%。","color":"ffaf42"},
	"guide":{"name":"精密制导","group":"微型导弹","stat":"+15%","text":"提高导弹转向速度。\n自动锁定可再改锁一次。","color":"90f682"},
	"spin":{"name":"永动转子","group":"加特林","stat":"+80%","text":"延长停火后的转速衰减时间。\n换目标后更快打出满射速。","color":"ff8570"},
	"swap":{"name":"快速换防","group":"手动接管","stat":"0 热量","text":"切塔后首发免热。\n各塔独立冷却 5 秒。","color":"ffba54"},
	"cross":{"name":"交叉火力","group":"手动接管","stat":"+60","text":"3 秒内手控三种塔命中同一\n目标，追加一次伤害。","color":"ff9262"},
	"watch":{"name":"智能值班","group":"自动防御","stat":"+15%","text":"AI 值班时散热更快。\n可与冷却大师叠加。","color":"67e6cc"},
	"coat":{"name":"防粘涂层","group":"防御","stat":"−40%","text":"缩短蛛网和黏液持续时间。\n导弹塔仍然免疫黏液。","color":"97e370"},
	"scent":{"name":"超强信息素","group":"魅惑","stat":"+2 秒","text":"普通虫 8 秒，小首领 4 秒。\n虫后和耿直小咬免疫。","color":"d399ff"},
	"friend":{"name":"生物亲和","group":"中立访客","stat":"+50%","text":"延长中立访客的停留时间。\n结盟后的能力时长不变。","color":"a9ee85"},
	"nitro":{"name":"液氮循环","group":"冷却大师进阶","stat":"每关 1 次","text":"首次过热立即解除并清热。\n全队共享一次机会。","color":"99cbff","requires":"cool"},
	"solo":{"name":"孤胆英雄","group":"专精 · 互斥","stat":"+25%","text":"手控炮塔伤害提高 25%。\nAI 炮塔伤害降低 20%。","color":"ff8f68","excludes":"auto"},
	"auto":{"name":"全自动防线","group":"专精 · 互斥","stat":"+15%","text":"AI 炮塔伤害提高 15%。\n手控炮塔伤害降低 15%。","color":"64deff","excludes":"solo"}
}
const GENERAL=["cool","coat","scent","friend","watch"]

static func eligible(id,owned):
	if not CARDS.has(id) or id in owned:return false
	var card=CARDS[id]
	if card.has("requires") and not card.requires in owned:return false
	return not card.get("excludes","") in owned
