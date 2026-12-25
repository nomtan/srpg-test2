# Character v2 量産 2: 種族ごとの頭身

> 対象: 通常頭身（Character v2 / `samples/JRPGCharacterEdit.tscn`）。ミニキャラは対象外。
> 前提資料: [キャラクター制作・エディット設計 v1](../../character/character-creator-design-v1.md) §6.2・§7。顔と体の分離は [character-v2-split-whole-characters.md](character-v2-split-whole-characters.md)。

## 1. 目的

エディタで種族を選ぶと、その種族の頭身の初期値と範囲（あわせて身長・体型の初期値）が決まるようにする。頭身スライダーはその種族の範囲の中だけで動く。

## 2. 決まっていること

- 目安の頭身: **ドワーフ 5 / 人間 6 / エルフ 7**（方針として決定済み）。
- 頭身は Head ボーンの等方スケールで変える（`scripts/character/v2/head_scale_modifier.gd`。アニメーション適用後に掛かり、首の継ぎ目は動かない）。
- 換算式（`HeadScaleModifier.scale_for_ratio`）:
  `head_scale = body_chin_z / ((頭身 − 1) × head_height)`
  standard では `body_chin_z` 0.866、`head_height` 0.134（`profiles/standard.json`）。首の長さスライダー `neck_length` を動かすと `body_chin_z` に `neck_length × 0.012` が足される（`character_assembler_v2.gd` の `set_head_ratio`）。

standard での換算値（首の長さ 0 のとき）:

| 頭身 | 4.5 | 5.0 | 5.5 | 6.0 | 6.5 | 7.0 | 7.5 |
|---|---|---|---|---|---|---|---|
| head_scale | 1.846 | 1.616 | 1.436 | 1.293 | 1.175 | 1.077 | 0.994 |

（拡大率 1.0 のときは約 7.46 頭身。）

## 3. 現状（2026-12-25 の feature/admin で確認）

- 頭身スライダーは全キャラ共通の範囲 `Appearance.RATIO_RANGE = (5.0, 7.5)`、初期値 6.0（`character_edit_screen.gd` の `DEFAULT`）。
- 種族の選択はない。代わりにプリセット「ドワーフ風」（5.0 頭身・身長 0.86・bulky 0.6・muscle 0.5）、「エルフ風」（7.0・1.08・slim 0.6）がある。
- 耳は「耳の形」で人間 / 尖り耳（`ear_pointed` シェイプキー）を別に選ぶ。
- 骨格プロファイルは `standard` だけ。`dwarf` プロファイルはまだない。
- レシピ（`user://character_edit/...`、`data/characters/standard/*.json`）には `race_id` がない。

## 4. 仕様（仮の値は §6 の決定で更新する）

### 4.1 `assets/characters/v2/races.json`（新規）

```json
{
  "version": 1,
  "default": "human",
  "races": [
    {"id": "human", "label": "人間", "profile": "standard",
     "faces": {"male": "human_male_001", "female": "human_female_001"}, "ear_type": "human",
     "head_ratio": {"default": 6.0, "min": 5.5, "max": 6.5},
     "height_scale": {"default": 1.0, "min": 0.9, "max": 1.1},
     "shapes": {}},
    {"id": "elf", "label": "エルフ", "profile": "standard",
     "faces": {"male": "human_male_001", "female": "human_female_001"}, "ear_type": "pointed",
     "head_ratio": {"default": 7.0, "min": 6.5, "max": 7.5},
     "height_scale": {"default": 1.08, "min": 1.0, "max": 1.15},
     "shapes": {"slim": 0.6}},
    {"id": "dwarf", "label": "ドワーフ", "profile": "standard",
     "faces": {"male": "human_male_001", "female": "human_female_001"}, "ear_type": "human",
     "head_ratio": {"default": 5.0, "min": 4.5, "max": 5.5},
     "height_scale": {"default": 0.86, "min": 0.8, "max": 0.92},
     "shapes": {"bulky": 0.6, "muscle": 0.5}}
  ]
}
```

- 範囲は設計書 §6.2 の仮の値。身長・体型の初期値は今のプリセット「ドワーフ風」「エルフ風」の値。
- 顔の土台は今は全種族で人間と同じ。種族ごとに分けるときは `faces` を差し替えるだけにする。
- 将来の項目（使える髪・頭の飾り・付属パーツ・肌色候補）は今回は入れない。

### 4.2 コード

1. 全体の範囲 `Appearance.RATIO_RANGE` を `(4.5, 7.5)` に広げる（ドワーフの下限のため）。
2. `scripts/character_edit/races.gd`（新規、`RefCounted`）: `races.json` を読み、`get(id)`、`ids()`、`clamp_ratio(id, value)`、`defaults(id)` を持つ。不明な id は `default` の種族として扱う。
3. レシピに `race_id` を足す。
   - `Appearance.apply_appearance()` は `race_id` の範囲で `head_ratio` / `height_scale` を丸める。
   - `race_id` の無い古いレシピは `human` として読むが、**頭身と身長は全体の範囲で丸めるだけにして値を変えない**（保存済みキャラの見た目を変えないため）。次に保存したときに `race_id` が書かれる。
4. エディタ（`character_edit_screen.gd`）:
   - 「体格」の先頭に「種族」の選択（人間 / エルフ / ドワーフ）を置く。
   - 種族を変えたら、頭身・身長・体型・耳の形をその種族の初期値に戻す（髪・目・色・装備はそのまま）。
   - 頭身スライダーの min / max を種族の範囲に付け替える。表示「%.1f 頭身」はそのまま。
   - プリセット「ドワーフ風」「エルフ風」は種族の選択と重なるので外す（他のプリセットは人間の範囲に収まるよう値を確かめる。「標準」「細身」は 6.5 で上限ちょうど、「太め」5.8 は範囲内）。
   - ランダム生成は種族も選び、頭身はその種族の範囲から選ぶ。
5. マップ配置（`SavedCharacter`）と `JRPGWorldSample2` の操作キャラは `apply_appearance()` を通るので、それ以上の変更は要らないはず。通らない経路があれば同じ丸めを入れる。

### 4.3 頭が大きくなることの影響（確認だけ）

- ドワーフ 5 頭身では頭が約 1.6 倍になる。高い襟・フードの体（`face_offset` を持つ体）で顎がめり込まないか。
- エルフ 7 頭身は戦闘カメラ（`scripts/camera/camera_controller.gd`、正射影 size 12）で顔が小さくなる。見え方を撮影して報告する。
- HP バー・選択マーカーの高さが頭の大きさで頭にかぶらないか（キャラの高さは `character_assembler_v2.gd` の身長の計算から取る）。

## 5. 検証

- `tools/asset_gen/character_pipeline/verify_races.gd`（Godot、headless）を作る:
  - 全種族の初期値で `current_ratio()` が `races.json` の `default` と ±0.01 で一致する（男女・素体の顔）。
  - 範囲外の値を渡すと種族の範囲に丸められる。
  - `race_id` の無い古いレシピ（頭身 6.5 など）を読むと、値がそのまま残る。
  - 種族を変えたとき、髪・目・色・装備が変わらない。
  - 最後に `DONE failures=N` を出す。
- `capture_character_v2.gd` に、3種族 × 男女の正面・側面・戦闘カメラの撮影を足し、`artifacts/character_v2/races/` に出す。

## 6. 未決（指示書を渡す前に決める）

1. **ドワーフの体**: (A) 今回は `standard` 骨格のまま、頭の拡大・身長 0.86・体型シェイプキーで表す（この指示書の範囲）。(B) 設計書 §3 のとおり `dwarf` プロファイル（短い脚・長く太い胴、test7 系。Hips 0.30 / Neck 0.71 / Head 0.76 前後）を作る。B は骨格・素体・クリップ・継ぎ目の規格を一式増やす別の作業になる。頭だけ大きいと「頭の大きい人間」に見える、という設計書の懸念があるので、A の撮影を見てから決めるのがよい。
2. **頭身の範囲**: 各種族 ±0.5 で固定するか、もっと広く選べるようにするか。

## 7. 完了条件

- エディタで種族を選ぶと頭身・身長・体型・耳が初期値になり、頭身スライダーがその範囲だけで動く。
- 保存済みレシピの見た目が変わらない。
- `verify_races.gd` が failures=0、撮影画像を `artifacts/character_v2/races/` に出している。
- `docs/character/character-creator-design-v1.md` §6.2 と §7.1・§7.2 を実装に合わせて更新する。
