# 超级物品包 1.2.0

[安装包](super-item-pack_1.2.0.zip) · [中文配方与使用说明](super-item-pack/README.md) · [浮游炮游戏内动画](preview/orbit-lasers.png) · [浮游炮实拍](preview/orbit-in-game.png) · [矿机动画](preview/twin-drill.png) · [验证记录](tests/last-run.txt)

[Factorio 官方模组页](https://mods.factorio.com/mod/super-item-pack) · [MIT 许可证](LICENSE)

支持《异星工厂》2.1.25 原版。1.2.0 将木杆供电扩大到 65×65，新增四面接带的直通木箱、三联激光浮游炮和扩容盔甲。源码和中英文文本位于 `super-item-pack/`。历史安装包可从 [1.1.0](super-item-pack_1.1.0.zip) 和 [1.0.0](super-item-pack_1.0.0.zip) 获取。

## 本地开发

```powershell
node tools/render-drill.mjs --pods
node tools/render-drill.mjs
.\tools\package.ps1
.\tools\verify.ps1 -GameDirectory 'D:\steam\steamapps\common\Factorio' -Graphics -Multiplayer
```

渲染脚本使用 Node 标准库，生成双钻头矿机的四向 24 帧动画，以及浮游炮的 16 个方向、图标和光效。验证脚本使用临时配置、场景和存档。它实测物流吞吐、供电、武器伤害、采集产量、仓储堆叠、炮塔档位及两个旧版本的存档升级。

`-Graphics` 用 Windows 图形客户端验证按下和释放射击键、随身仓存取界面以及角色存档重载，并从实际游戏画面生成浮游炮动画。`-Multiplayer` 用 Factorio 模拟接口创建两个独立的游戏玩家，验证盔甲交接和遗体回收。`-ExpansionOnly` 只运行 1.1 和 1.2 的新增设备场景。

## 场景接口

| 调用 | 结果 |
|---|---|
| `remote.call("super-item-pack", "set_route", robot, source, destination)` | 为同阵营、同地图的两个箱子设置路线。支持普通木箱、铁箱、钢箱和直通木箱。成功返回 `true`。 |
| `remote.call("super-item-pack", "set_turret_range", turret, tiles)` | 射程可设为 6 至 120 的 6 的倍数。返回当前炮塔实体。切换成功后原实体引用失效，无效输入返回 `nil`。 |
