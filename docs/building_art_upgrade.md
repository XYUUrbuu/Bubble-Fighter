# 六大主题地图建筑素材升级说明（`art/landmarks/`）

本分支用于存放六张主题地图全部 **18 张建筑素材**（6 张中央 `3×3` 地标 + 12 张左右两翼 `2×1` 市集摊位）的绘本精修升级版本，统一采用日式绘本风 3/4 俯视视角、深可可手绘描边与柔和日光材质，匹配各主题地图配色。

## 替换素材清单（共 18 张透明 PNG）

| 地图主题 | 中央 `3×3` 地标 (`384×384`) | 左翼 `2×1` 摊位 (`256×128`) | 右翼 `2×1` 摊位 (`256×128`) |
| :--- | :--- | :--- | :--- |
| **花园竞技场** (`garden`) | `art/landmarks/landmark_garden.png`（暖阳花车） | `art/landmarks/stall_garden.png`（花茶市集摊） | `art/landmarks/stall_b_garden.png`（蜜糖烘焙摊） |
| **蔷薇回廊** (`rose`) | `art/landmarks/landmark_rose.png`（蔷薇马车） | `art/landmarks/stall_rose.png`（蔷薇香氛坊） | `art/landmarks/stall_b_rose.png`（蔷薇甜点亭） |
| **阶梯花圃** (`nursery`) | `art/landmarks/landmark_nursery.png`（青瓷花房） | `art/landmarks/stall_nursery.png`（嫩芽玻璃亭） | `art/landmarks/stall_b_nursery.png`（花露育苗铺） |
| **星叶广场** (`starleaf`) | `art/landmarks/landmark_starleaf.png`（星叶喷泉） | `art/landmarks/stall_starleaf.png`（星叶祈愿亭） | `art/landmarks/stall_b_starleaf.png`（微光星茶铺） |
| **新春庙会** (`newyear`) | `art/landmarks/landmark_newyear.png`（迎春爆竹台） | `art/landmarks/stall_newyear.png`（冰糖葫芦铺） | `art/landmarks/stall_b_newyear.png`（年糕灯笼坊） |
| **圣诞雪镇** (`christmas`) | `art/landmarks/landmark_christmas.png`（星愿圣诞树） | `art/landmarks/stall_christmas.png`（热可可小屋） | `art/landmarks/stall_b_christmas.png`（姜饼糖果铺） |

## 规格与接入说明

- **尺寸与对齐**：
  - 中央 `3×3` 地标统一为 `384×384` RGBA 透明 PNG（2× 高清规格，底部居中留白对齐，可直接替换原图不改动 `CenterLandmarkSystem` 代码）。
  - 左右两翼 `2×1` 摊位统一为 `256×128` RGBA 透明 PNG（严格保持建筑原始比例并透明补齐 `2:1` 画布，防止 Godot `draw_texture_rect` 拉伸变形，无需改动 `Board` / `MarketStallSystem` 代码）。
- **本地与反重力同步步骤**：
  1. 切换到本分支：`git fetch origin && git checkout feat/map-buildings-art-upgrade`
  2. 将配套压缩包 `bubble_fighter_buildings_upgrade.zip` 解压到项目根目录，覆盖 `art/landmarks/` 下对应的 18 张 PNG。
  3. 用 Godot 4 打开项目自动刷新 `.import` 缓存，或让反重力执行自动化测试与实机截图验证。
  4. 确认效果无误后提交并推送本分支，再通过 Pull Request 合并至 `main`。
