# KZZ Raid Toolbox · KZZ 打本工具箱

[简体中文](#简体中文) · [English](#english)

## 简体中文

KZZ 打本工具箱是面向《魔兽世界》无限服的副本辅助插件。开打前核对缺失增益和背包消耗品，战斗中查看饰品、装备触发和 DBM 技能计时。输入 `/kzzfb` 或点击小地图旁的红色 **K** 打开设置，在「UI 编辑」中移动各模块。

### 主要功能

- **团队增益密语** — 点击缺失图标向队友请求野性印记、耐力、智力、精神或骑士祝福。队里只有一名骑士时请求王者，多名时优先使用 PallyPower 分配。没有分配时，可按实际施法记录找人。五人本和团本可选在复活后脱战时自动请求。
- **磨刀石与药剂** — 根据职业、天赋、武器和背包库存推荐磨刀石、武器油、毒药和药剂。鼠标左右键可选择首选和次选，缺货时按可用物品顺延。
- **双天赋饰品轮换与装备监控** — 分别保存两套天赋的饰品队列。支持装备触发、武器附魔的增益和冷却显示，双持十字军按主手和副手分别显示。触发时经典金边亮起，图标尺寸保持不变。
- **副本计时与战斗提示** — DBM 全程计时条显示剩余时间，竖向时间轴显示即将到来的技能。可按需开启图腾、目标减益、爆发和冷却就绪提示。
- **备货清单** — 按天赋显示材料与药剂的库存缺口，搭配 Auctionator 可生成待采购清单。

### 安装

1. 从仓库的 **Code → Download ZIP** 下载源码。解压后将包含 `KzzRaidToolbox.toc` 的目录改名为 `KzzRaidToolbox`。
2. 把该目录放到 `World of Warcraft/_forever_/Interface/AddOns/` 下，完整重启客户端。
3. 在角色选择界面启用插件，进游戏输入 `/kzzfb`。

支持无限服客户端，界面版本 `16001`。插件根据客户端语言显示简体中文、繁体中文或英文。PallyPower、Auctionator 和 DBM 各自用于对应的联动功能，可按需安装。

原创部分使用 [MIT 许可证](LICENSE)。LibCustomGlow 的版权及许可声明见 [第三方许可](Licenses/LibCustomGlow-1.0.txt)。

## English

KZZ Raid Toolbox is a dungeon and raid addon for **World of Warcraft: Forever**. Check missing buffs and consumables before the pull, then track trinkets, gear procs and DBM timers during combat. Enter `/kzzfb` or click the red **K** by the minimap. Use the layout editor to move each module.

### Features

- **Raid buff whispers** — Click a missing buff to request Mark of the Wild, Fortitude, Intellect, Spirit or a paladin blessing from a teammate. With one paladin, the addon requests Kings. With several, it checks PallyPower assignments first and can fall back to the paladin who actually cast the blessing. Dungeons and raids can optionally request buffs after you revive and leave combat.
- **Weapon coatings and elixirs** — Recommendations follow your class, spec, weapon and bag contents. Left-click for the preferred item and right-click for the next available choice. The addon moves to the next choice as supplies run out.
- **Trinket swaps and gear tracking** — Keep separate trinket queues for each spec and track supported gear procs and enchant cooldowns. Dual Crusader enchants are shown separately for each hand. The classic gold glow keeps the icon the same size.
- **Encounter timers and combat tracking** — DBM full timer bars show time remaining. A vertical timeline highlights casts that are approaching. Optional trackers cover totems, target debuffs, burst effects and cooldown readiness.
- **Raid supply lists** — Compare your inventory with per-spec supply targets and prepare an Auctionator shopping list.

### Installation

1. Download the source from **Code → Download ZIP**. Extract it and name the folder containing `KzzRaidToolbox.toc` **KzzRaidToolbox**.
2. Put that folder in `World of Warcraft/_forever_/Interface/AddOns/` and restart the client.
3. Enable the addon on the character selection screen and enter `/kzzfb` in game.

Supports the Forever client with interface version `16001`. The addon selects Simplified Chinese, Traditional Chinese or English based on your client language. PallyPower, Auctionator and DBM are optional integrations.

Original project code and assets are available under the [MIT License](LICENSE). See the [LibCustomGlow notice](Licenses/LibCustomGlow-1.0.txt) for its copyright and license.
