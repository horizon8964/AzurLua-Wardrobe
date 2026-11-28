# AzurLua-Wardrobe

**本地皮肤装扮** · wardrobe.local **0.1.2**

Author: **horizon8964** · [MIT](LICENSE) · Windows x64

This repository contains only this optional mod. The loader and EXE manager are maintained separately in **AzurLua**.

## 安装 / Install

1. 先安装独立仓库 AzurLua 的 EXE 加载器（推荐 0.2.14，运行时脚本需 0.2.12+）。
2. 从本仓库 Releases 下载 `wardrobe.local-0.1.2.zip`。
3. 在管理器点击 **导入 Lua 模组**，选择 ZIP 后勾选启用；导入默认关闭。
4. 正常启动游戏进入大世界，在管理器打开此模组配置。

## 使用

0.1.2 补齐皮肤专属技能的槽位绑定，修复小玉“桃兔绮乐”无法释放大招的问题；停用或还原时恢复原技能槽位。

在管理器选择当前队伍中的角色及已存在本地的皮肤，点击应用。已实测涂山小玉“桃兔绮乐”和阿比“羽梦颂歌”的外观、技能及伤害。不下载游戏资源、不购买皮肤、不改变账号拥有状态。停止或点击全部还原可恢复。

## Tests and packaging

Build the separate AzurLua source, then run:

```powershell
powershell -ExecutionPolicy Bypass -File .\test.ps1 -LoaderRoot ..\AzurLua
python tools/package.py --output release
```

The test fixture/runtime are supplied by the loader tree; module source is only under `mod/`. Packaging creates one ZIP that the manager can import and refuses to overwrite an existing archive.

## Compatibility

Currently tested on the Chinese client. Other clients and game versions require runtime/API validation. No game models, textures, executables, personal configuration or runtime logs are included.
