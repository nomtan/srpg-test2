# 新大陸（JRPGWorldSample2）

`samples/JRPGWorldSample2.tscn` の 400 m 四方の土地はそのまま北西に残し、碧の海を内湾にして 1600 m 四方へ広げたもの。地名・地形・建造物は本作オリジナル。

## エリア

| エリア | 中心 (x, z) | 見どころ |
|---|---|---|
| 灰風の大草原 | (236, 800) | 風哭きの列石、灰瀬川、崩れた水道橋、見張り塔 |
| 常夜の樹海 | (700, 900) | 巨木、発光茸、月鏡の泉と祠 |
| 琥珀の砂海 | (1265, 410) | 砂丘、砂岩の卓状台地、風食アーチ、オアシス |
| 砂葬都市ザハル | (1255, 482) | 段ごとにねじれた大ピラミッド、列柱の参道、埋もれた街区 |
| 奈落の墓廊 | (735, 1330) | 歩いて通り抜ける屋内ダンジョン（中に入ると屋根が外れて見える） |
| 冥蝕の荒野 | (1300, 1310) | 蝕環の門、黒曜の砦、瘴気溜まり、巨獣の肋骨 |

## 操作

- F8: 次の土地へ移動　F9: 画質切替（自動→低→中→高）　F3: バイオーム表示　F4: SRPGモード

## ファイル

| ファイル | 役割 |
|---|---|
| `frontier_world.gd` | 配置表、地形、バイオーム、街道の切土・盛土 |
| `frontier_sites.gd` | 建造物の配置（墓廊の間取りは `CATACOMB_PLAN`） |
| `frontier_kit.gd` | 石積み・円柱・曲線部材と、固有植物のメッシュ |
| `frontier_structures.gd` | 建造物のセル単位の結合・読み込み・解放、灯りの使い回し |
| `frontier_mood.gd` | 地域ごとの霧・空・光・浮遊物 |
| `field_quality.gd` | 画質プリセットと自動調整 |

土台の `open_field_world.gd` は、`mesa_specs` / `river_specs` / `path_specs` / `label_specs` / `shots` を `_init` で差し替えるだけで別の土地を作れる。`wide_field_world.gd` の重複コードもこれに統合した。

## 負荷対策

- 崖の岩を 64 m セルに分割し、150 m 以遠は低ポリゴン版（以前は全部が常に描画されていた）
- 230 m 以遠の森は 1 本約 1,400 → 約 100 ポリゴンの樹冠にまとめる
- 建造物はセルごと・素材ごとに 1 メッシュ。生成はワーカースレッド
- 建造物の実ライトは最寄りの 6 灯だけ
- 台地と坂はセル索引で引くので、増やしても高さ計算が重くならない

## 検証

```
godot --headless --path . -s res://scripts/world_jrpg/verify_frontier.gd    # 街道・墓廊の踏破、読み込みと解放
godot --headless --path . -s res://scripts/world_jrpg/verify_streaming.gd   # 継ぎ目、再生成の一致
godot --path . -s res://scripts/world_jrpg/capture_views.gd -- --views=steppe,wood,city,gate --out=/tmp/shots
```

`.blend` を含むため、Blender の場所が未設定の環境では初回インポート全体が止まる。エディタ設定で Blender のパスを指定する。
