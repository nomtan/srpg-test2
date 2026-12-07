# Character v2 Phase 2 - Step 1: 顔のカスタム — 目（色・大きさ・目つき）をパターンから選ぶ

> 種別: 作業指示書（Claude Code 向け）
> 設計の前提: [character-creator-design-v1.md](../../character/character-creator-design-v1.md)
> 対象: `samples/JRPGCharacterEdit.tscn`（`scripts/character_edit/character_edit_screen.gd`）、`scripts/character/v2/character_assembler_v2.gd`

## 位置づけ

Phase 2 では、キャラクターエディット（`JRPGCharacterEdit.tscn`）で**顔の部品を、用意したパターンから選べる**ようにする。値を自由に動かすスライダーではなく、見た目を確認済みのパターンを並べて選ぶ方式にする（破綻した顔が作れないようにするため）。

| Step | 部品 | 選べるもの（例） | 新しいアートが必要か |
|---|---|---|---|
| **1（本書）** | **目** | 色（8色）、大きさ（4段階）、目つき（標準・つり目・たれ目・離れ目・寄り目） | 不要。顔の土台にシェイプキーを生成スクリプトで足す |
| 2 | 鼻 | 小さい・標準・高い・丸い など | 必要（顔の土台のシェイプキーを Blender で作る） |
| 3 | 耳 | 標準・エルフ耳・小さい など | 必要（シェイプキー、または耳の差し替えメッシュ。Step 3 の指示書で決める） |
| 4 | 眉・口・目のデザイン | 眉の形、口の形、目の形（`eye_set`） | 必要（眉・口の板、目のテクスチャセット） |

本stepで作る仕組みは、Step 2 以降でもそのまま使う。

- パターンの登録ファイル（`face_patterns.json`）
- 顔の土台にシェイプキーを入れて、Godot 側で値を設定する経路
- エディット画面の選択UIとレシピの `face` 欄

---

## 現状の整理（2026-12-07 時点のローカル `main`）

| 項目 | 内容 |
|---|---|
| 顔の土台 | `assets/characters/v2/face/human_{male,female}_001/model.glb`。`build_v2_parts.py`（`v2_eyes.py`）が生成する。目の周りは作り直され、**くぼみ（まぶたの縁・内壁・底）**がメッシュに含まれる。開口は全顔共通の楕円で、半径 `a = 0.013`、`b = 0.0072`（身長 1.0 換算） |
| 目の板 | `eyes/eye_plate.glb`（`EyeL` / `EyeR`）。開口の 1.3 倍の楕円で、まぶたの縁より 0.0015 奥に置き、縁で端を隠す。顔ごとの配置は `eyes.json` の `sides.<side>.transform_godot` にある |
| 実行時 | `character_assembler_v2.gd` の `_build_eyes()` が、板の頂点を head モデル空間へ移した `ArrayMesh` を作り（`_skinned_plate`）、`head` ボーンに 100% でスキンする。bind はレスト姿勢の逆行列。アニメーションと `HeadScaleModifier` に顔と同じように追従する |
| 目の色 | `set_eye_color()` で虹彩を着色する（`eye_plate.gdshader` の虹彩マスク）。**エディット画面にはまだUIがない** |
| 目の表情 | `set_eye_expression()`（open / closed）、`blink()` |
| エディット画面 | 性別、体格のプリセットとスライダー、首の細さ、肌の色（見本の色ボタン＋任意の色）、アニメ、表示、レシピの保存と読み込み（`user://character_edit/recipe.json`） |
| 顔の土台の既存シェイプキー | `neck_thin` |

目の大きさと位置を変えるには、**目の板だけでなくくぼみも動かす必要がある。** 板だけを動かすと、板の端がまぶたの縁から出たり、穴の中で目がずれて見えたりするためである。

---

## P0: 着手前の確認（必須）

1. `git log` で、2026-12-07（`24256e56`）から次のファイルが変わっていないかを確認して報告する。`v2_eyes.py`、`build_v2_parts.py`、`verify_v2_parts.py`、`character_assembler_v2.gd`、`character_edit_screen.gd`、`profiles/standard.json`
2. 既存の検証が通ることを確認する：`verify_v2_parts.py`、`capture_character_v2.gd`、`capture_character_edit.gd`。**ここで撮った画像を、回帰比較の基準として保存する**（`artifacts/character_v2/phase2_step1/before/`）。
3. 結果を `docs/dev/phase/character-v2-phase2-step1-report.md` の冒頭に記録してから実装に入る。

---

## 目的

- エディット画面で、目の**色・大きさ・目つき**をパターンから選べるようにする。選ぶとその場で反映される。
- 大きさと目つきを変えても、くぼみと目の板が一緒に動き、まぶたの縁が板の端を隠し続けること。
- 選んだパターンをレシピに保存し、読み込むと同じ見た目に戻ること。
- 目の表情（open / closed、まばたき）とは独立に保つこと。
- 「標準」を選んだときは、今と同じ見た目になること。

### スコープ外

- 鼻・耳・眉・口（Step 2〜4）、目のデザイン（`eye_set`）の切替（Step 4）
- 目の板のない頭（`head/<id>` の、キャラクター1体分の頭）では何もしない。UIを無効にして「この頭は未対応」と表示する
- ゲーム本編（ユニット生成など）でのレシピの読み込み

---

## 設計

### 1. パターンの登録（`assets/characters/v2/face_patterns.json`、新規）

エディット画面とアセンブラの両方がこのファイルを読む。**パターンを足すときは、このファイルに追記するだけで済む**ようにする。

```json
{
  "version": 1,
  "eye_color": [
    {"id": "blue",   "label": "青",   "color": "#4d80d9"},
    {"id": "green",  "label": "緑",   "color": "#4f9a5a"},
    {"id": "brown",  "label": "茶",   "color": "#7a5236"},
    {"id": "amber",  "label": "琥珀", "color": "#c98a2e"},
    {"id": "grey",   "label": "灰",   "color": "#8a9099"},
    {"id": "violet", "label": "紫",   "color": "#8a5cc4"},
    {"id": "red",    "label": "赤",   "color": "#c0393b"},
    {"id": "black",  "label": "黒",   "color": "#2b2b33"}
  ],
  "eye_size": [
    {"id": "small",  "label": "小さめ",     "layout": {"eye_size": -0.6}},
    {"id": "normal", "label": "標準",       "layout": {}},
    {"id": "large",  "label": "大きめ",     "layout": {"eye_size": 0.6}},
    {"id": "xlarge", "label": "とても大きい", "layout": {"eye_size": 1.0}}
  ],
  "eye_shape": [
    {"id": "normal",  "label": "標準",   "layout": {}},
    {"id": "upturn",  "label": "つり目", "layout": {"eye_tilt": 1.0, "eye_height": 0.2}},
    {"id": "droop",   "label": "たれ目", "layout": {"eye_tilt": -1.0}},
    {"id": "wide",    "label": "離れ目", "layout": {"eye_spacing": 0.8}},
    {"id": "close",   "label": "寄り目", "layout": {"eye_spacing": -0.6}}
  ],
  "defaults": {"eye_color": "blue", "eye_size": "normal", "eye_shape": "normal"}
}
```

- 色の値と各パターンの数値は**初期値**である。撮影結果（V2）を見て調整してよい。調整したら理由を report に書く。
- `layout` の値は -1〜1 で、内部パラメータ（下記 §2）の正規化値を表す。大きさのパターンは `eye_size`、目つきのパターンは間隔・高さ・傾きを持ち、**両方を足し合わせて使う**（例：「大きめ」＋「つり目」）。
- 既定の目の色 `blue` は、`character_assembler_v2.gd` の `eye_color` の既定値（`Color(0.3, 0.5, 0.85)` ≒ `#4d80d9`）と同じにする。

### 2. 内部パラメータと顔の土台のシェイプキー（Blender、`v2_eyes.py`）

パターンは、次の4つの内部パラメータの組み合わせで表す。UIには出さない。

| パラメータ | + の向き | ±1.0 のときの実寸（初期値、身長 1.0 換算） |
|---|---|---|
| `eye_spacing` | 両目が外へ離れる | ± 0.004 |
| `eye_height` | 上へ | ± 0.003 |
| `eye_size` | 大きくなる（開口・板とも） | ± 15% |
| `eye_tilt` | 目尻が上がる（左右とも） | ± 10° |

実寸は `profiles/standard.json` の `eyes.layout` に1か所だけ書く。

**シェイプキーは 1パラメータにつき2つ、計8つ作る**（`eye_spacing_pos` / `eye_spacing_neg` …、値は 0〜1）。左右の目は1つのキーで同時に動かす。

- 正負を別のキーにする理由：くぼみは皮膚の曲面に沿わせて作るので、動きが線形にならない。各キーが、その向きの端で正確な形を持つようにする。
- **キーの形は、変えた目のフレームでくぼみを作り直して求める。** `carve_eye` は、目のフレーム（中心・`roll`・`a`/`b`）から、まぶたのリング・縁・内壁・底を作っている。フレームを次のように変えて同じトポロジで作り直し、その頂点位置をキーの形にする。
  - 間隔・高さ：中心を `ex`・`ez` 方向へずらし、皮膚の近似面（`fit_skin`）に沿わせる
  - 大きさ：`a`・`b` と横方向の寸法を倍率で拡縮する。奥行きの寸法（`PLATE_GAP` など）は変えない
  - 傾き：`roll` に角度を足す
  
  頂点の剛体移動で済ませないこと。まぶたの縁が皮膚から浮いたり沈んだりする。
- **作り直す領域の外の面は動かさない。** 動きは、作り直した領域の中にあるまぶたのリング（`LID_RINGS`）で吸収する。全キーの端でも余裕が足りなければ、顔ごとの `delete_r`（男性 1.5 / 女性 2.0）を広げてよい。その場合は基準の形も変わるので、report に理由を書き、回帰比較（V1）で差が目の周りだけにあることを示す。
- UV はシェイプキーでは変わらないので、まぶたのリングの肌テクスチャが少し伸び縮みする。目の周りは肌色で塗り直してあるので目立たない想定だが、V2 で確認する（特に眉の近く）。
- 首の切り口の頂点は、どのキーでも動かないこと。

### 3. 目の板の追従（`eyes.json`）

各キーの端での板の配置を、`eyes.json` の `layout.<side>.<key>` に書き出す（`origin` と `columns`、今の `transform_godot` と同じ形式。作り直したフレームから `godot_transform` で求める）。

Godot 側では、板の配置をキーの値で**線形に混ぜた affine 変換**にする。シェイプキーも頂点を線形に混ぜるので、混ぜ方をそろえてくぼみとずれないようにするためである。

```text
T0  = sides.<side>.transform_godot            基準の配置
D_k = T_k * T0.affine_inverse()               キー k の端での、head モデル空間の変位
M   = I + Σ_k  w_k * (D_k - I)                 w_k はキー k の値（0〜1）。行列の成分ごとに線形に混ぜる
```

`M` は直交行列にならないが、そのまま使う（直交化すると、くぼみとずれる）。

### 4. `character_assembler_v2.gd` の追加

```gdscript
const FACE_PATTERNS_PATH := "res://assets/characters/v2/face_patterns.json"

## Selected face patterns by kind (eye_color, eye_size, eye_shape; later nose, ears ...). Missing = defaults.
@export var face_patterns := {}

static func load_face_patterns() -> Dictionary
func set_face_pattern(kind: String, id: String) -> void
func get_face_pattern(kind: String) -> String
func has_eye_layout() -> bool
```

- `set_face_pattern`：ID が登録にない場合は `push_warning` を出して既定値にする。値を保存し、種類ごとに適用する。
  - `eye_color`：`set_eye_color(Color.html(...))`
  - `eye_size` / `eye_shape`：両パターンの `layout` を足し、各パラメータを `clampf(-1, 1)` してから `_apply_eye_layout()` を呼ぶ
- `_apply_eye_layout()`：
  1. 顔の土台（`head_mesh`）のシェイプキー `eye_<p>_pos` / `_neg` に、`maxf(v, 0)` / `maxf(-v, 0)` を設定する。
  2. 目の板は、**メッシュを作り直さず、`Skin` の bind で動かす**。板の頂点は head モデル空間にあり、最終位置は `bone_pose * bind * v` になる。そこで bind を `rest_inverse * M` にすれば、`M` だけ動き、アニメーションと頭身の拡大にもそのまま追従する。
     ```gdscript
     plate.skin.set_bind_pose(0, skeleton.get_bone_global_rest(bone).affine_inverse() * m)
     ```
- 板の `Skin` は左右それぞれ個体ごとに持つ（今も個体ごとに作っている）。板の `ArrayMesh` は顔の土台ごとに共有してよい（face id ごとの `static` キャッシュ）。
- `set_head()` → `_build_eyes()` の後で、保持している `face_patterns` を再適用する（性別や頭を替えても選択が残るように）。
- 目の板のない頭、またはシェイプキーのない顔では、選択は保持するが何もしない（`has_eye_layout()` は偽を返す）。エラーは出さない。
- `blink()` / `set_eye_expression()` はテクスチャを替えるだけなので、配置と色に影響しないことを V3 で確かめる。

### 5. エディット画面（`character_edit_screen.gd`）

「肌の色」の前に、見出し「顔」を追加する。

| 要素 | 内容 |
|---|---|
| 目の色 | 色見本つきのボタンを並べる（肌の色の `_swatch` と同じ見た目）。`face_patterns.json` の `eye_color` から生成する |
| 目の大きさ | ボタンを1行に並べる。`eye_size` から生成する |
| 目つき | ボタンを並べる。`eye_shape` から生成する |
| 選択中の表示 | 選んでいるボタンを押した状態で表示する（`toggle_mode` ＋ `ButtonGroup`） |
| 目を閉じる | open / closed の切替ボタン（確認用） |
| 顔アップ | 「表示」に「顔」ボタンを足す（`set_framing("face")`。頭を正面から大きく写す） |
| 無効化 | `has_eye_layout()` が偽の頭では、大きさと目つきを無効にし、「この頭は未対応」と表示する |

ボタンはすべて `face_patterns.json` から生成する。**パターンの一覧をスクリプトに書かない。**

レシピ：

- `recipe()` に `"face": {"eye_color": "blue", "eye_size": "normal", "eye_shape": "normal"}` を追加する。Step 2 以降は、この `face` に `nose` や `ears` を足していく。
- `apply_recipe()`：`face` がない、または ID が不明なら既定値にする。古いレシピも読めること。
- `DEFAULT` と `reset_recipe()`：`face_patterns.json` の `defaults` に戻す。
- `randomize_recipe()`：各種類からランダムに1つ選ぶ。
- `set_sex()`：今の体格や肌の色と同じく、顔の選択も引き継ぐ。

### 6. 設計書の更新

`character-creator-design-v1.md` を次のように更新する。

- §5.3「板の位置・大きさ・曲がりは顔の土台ごとに1回決める」を改める：「基準の配置は顔の土台ごとに1回決め、目の大きさ・目つきは顔のシェイプキーと板の bind で付ける」
- §7.1 の CharacterRecipe に `face`（パターン ID）を追加する
- §7.2 の登録データに `face_patterns.json` を追加する

---

## 検証

| ID | 内容 | 合格条件 |
|---|---|---|
| V1 | 標準での回帰 | 大きさ・目つきが「標準」、色が `blue` のとき、P0 の基準画像と全画素の差が 1/255 以下。`delete_r` を変えた場合は、差が目の周りだけにあることを差分画像で示す |
| V2 | 全パターンの見た目 | 男女それぞれ、大きさ×目つき（4×5 = 20通り）の顔アップのグリッド画像を、正面・斜め45°・真横で撮る。確認すること：板の端がまぶたの縁から出ない／くぼみの底や内壁が見えない／まぶたの縁が浮かない・沈まない／肌の伸びが目立たない／寄り目で目頭どうしが近づきすぎない。目の色8色の一覧も撮る |
| V3 | 表情との独立 | パターンを選んだ状態で open / closed とまばたきを切り替え、配置と色が保たれる |
| V4 | 個体の分離 | ランダムなレシピの30体を並べ、互いの選択が混ざらない。目の板のメッシュ・テクスチャ・マテリアルの数が変更前と同じか少ない |
| V5 | 数値検証 | `verify_v2_parts.py` に追加する。男女それぞれ、4パラメータの ±1 の全組み合わせ（16通り）でシェイプキーを混ぜた顔と、`M` で動かした板を作る。板の縁がまぶたの縁より奥にある（最小の隙間 > 0、目標は `PLATE_GAP` の半分以上）。三角形が潰れていない（最小の面積と角度を report に記録）。首の切り口がどのキーでも動かない |
| V6 | 追従 | idle / walk / run、頭身 5.0 / 7.5、首の細さ 0 / 1 で、目の板がくぼみに収まったまま追従する |
| V7 | 既存スイート | `verify_v2_parts.py`、`capture_character_v2.gd`、`capture_character_edit.gd` がすべて PASS する |
| V8 | レシピ | 選んで保存し、リセットしてから読み込むと同じ見た目に戻る。`face` のない古いレシピも読める。性別を替えても選択が残る |

---

## 成果物

- `assets/characters/v2/face_patterns.json`（新規）
- `tools/asset_gen/character_pipeline/v2_eyes.py`（8キーと `eyes.json` の `layout` の生成）。必要なら `build_v2_parts.py` も変更する
- 作り直した `assets/characters/v2/face/human_{male,female}_001/model.glb` と `eyes.json`
- `assets/characters/v2/profiles/standard.json`（`eyes.layout`）
- `tools/asset_gen/character_pipeline/verify_v2_parts.py`（V5 の検証を追加）
- `scripts/character/v2/character_assembler_v2.gd`、`scripts/character_edit/character_edit_screen.gd`
- 撮影スクリプト `tools/asset_gen/character_pipeline/capture_face_patterns.gd`（`capture_character_edit.gd` の流儀で書く。出力先は `artifacts/character_v2/phase2_step1/`）
- `docs/character/character-creator-design-v1.md` の更新（§5.3、§7.1、§7.2）
- `docs/dev/phase/character-v2-phase2-step1-report.md`：P0 の結果、パターンの数値と範囲を調整した場合はその理由、`delete_r` の変更有無、V1〜V8 の結果、V2 のグリッド画像とエディット画面のスクリーンショット

## 完了条件

- V1〜V8 がすべて合格している。
- `JRPGCharacterEdit.tscn` で目の色・大きさ・目つきを選ぶと、その場で反映される。保存したレシピを読み込むと同じ見た目になる。
- パターンを1つ追加するのに、`face_patterns.json` への追記だけで済む（大きさ・目つきは ±1 の範囲内の組み合わせに限る）。

## Step 2 以降への申し送り（記録のみ・実装しない）

- **鼻（Step 2）**：顔の土台に、パターンごとのシェイプキー（例 `nose_small`、`nose_high`）を Blender で作る。`face_patterns.json` に `nose` を追加し、`layout` の代わりに `shapes: {"nose_high": 1.0}` を持たせる。目と同じ `set_face_pattern` の経路で適用する。鼻は UV の伸びが目立ちやすいので、検証項目に入れる。
- **耳（Step 3）**：エルフ耳くらいの変形ならシェイプキーで足りるか、耳を差し替えるメッシュ（`head` ボーンに装着）が要るかを、Step 3 の最初に試作して決める。髪で耳が隠れる髪型との組み合わせも確認する。
- **眉・口（Step 4）**：別板にする（設計書 §5.3 の推奨どおり）。眉は皮膚の上に貼る板なのでくぼみは要らないが、顔のテクスチャから眉を塗り消す処理が要る（`v2_eyes.py` の in-paint を流用する）。
- **目のデザイン（Step 4）**：開口は全顔共通なので、`eye_set` を替えてもくぼみと本stepのシェイプキーはそのまま使える。テクスチャセットごとに、目の形（アルファ）が開口に収まることを検証項目にする。
- **シェイプキーの名前**：顔の土台のキーは Step を追うごとに増える。名前の規則（`<部位>_<項目>`、正負があるものは `_pos` / `_neg`）と、実寸を profile に1か所だけ書く方式を維持する。
