# Character v2 Step 1 — 素体（男女）で standard 骨格を作り、顔を分離して目の板と頭身調整を試す

> 2026-12-07 更新: 女性素体を追加。顔の土台を共通化する方式（方式A）と目の板（§5 の 1E）を追加。

> 種別: 作業指示書（Claude Code 向け）
> 設計の前提: [docs/character/character-creator-design-v1.md](../../character/character-creator-design-v1.md)
> 種族別の頭身・拡大率: Claude Sheet「種族別 頭身・体格パラメータ」（ドワーフ5 / 人間6 / エルフ7頭身）
> このステップは**試作**。JRPGWorldSample5（キャラクターエディタ）は次以降のステップで作る。

---

## 1. 目的

1. 男性素体001から **`standard` プロファイルの基準骨格（rest pose 固定）** を作り、女性素体001も同じボーン名で載せる。
2. 素体を **体（首から下）と顔の土台（首から上）** に一定の高さで切り分け、同じ骨格で組み立て直せるようにする。
3. 男女の顔の土台の **目の部分をくぼみとして作り直し、目の板（左右1枚ずつ）を入れる**。目の色と表情（開く／閉じる）を切り替えられるようにする。
4. Godot 上で **Head ボーンの拡大率を変えて頭身（5 / 6 / 7）を切り替え**、首のつなぎ目が破綻しないことを確認する。
5. 既存キャラ（test2 / test4 / noa_001）の頭を切り出して素体の体に載せ、**頭の差し替え** が成り立つかを確認する（移行期間の確認用。本番は顔の土台＋髪パーツ）。

## 2. 入力

| ファイル | 内容 |
|---|---|
| `assets/characters/tripo/base/standard_male/001/model_whole.glb` | **正式な原本**。Tripo 一体型、静的メッシュ、材質1つ、Tポーズ、約1.6万頂点、身長1.0 |
| `assets/characters/tripo/base/standard_male/001/model.glb` | Tripo のパーツ分割版（6パーツ）。服の境目で切れていて規格に合わないため **使わない**（比較用に残す） |
| `assets/characters/tripo/base/standard_female/001/model.glb` | **女性素体の原本**。Tripo 一体型、静的メッシュ、材質1つ、Tポーズ、約1.7万頂点、身長1.0。継ぎ目のない1つのメッシュ（穴なし） |
| `assets/characters/tripo/characters/{test2,test4,noa_001}/model.glb` | 頭の切り出し元（1D） |
| `tools/asset_gen/character_pipeline/build_rigged_character.py` | 既存の一体型リグ付与。ボーン名・布チェーン・クリップ・ウェイト処理を流用する |

素体001の実測（身長1.0換算、Blender Z-up）:
- 顎 ≈ 0.865、頭頂 1.0（坊主頭）→ 約7.4頭身
- 股下 ≈ 0.475、手の高さ ≈ 0.74、腕の全幅 ≈ 0.977
- 首の最も細い位置 ≈ 0.86〜0.88（幅 約0.067）
- 短パンの裾がギザギザ、胸元に毛のような模様あり（試作ではそのまま）
- 目は顔の表面にテクスチャで描かれているだけ（くぼみなし）

女性素体001の実測:
- 顎 ≈ 0.865〜0.87、頭頂 1.0（坊主頭）→ 約7.5頭身
- 目の部分は顔の表面が浅く（約1〜2cm相当）内側にくぼみ、その中に別の面があって目が描かれている。形とテクスチャが崩れている（三角形の模様が見える）。鼻・口まわりも荒い
- 短パンの裾がギザギザ

## 3. 守ること

- `assets/characters/tripo/` 以下の原本は **上書き禁止**。
- 既存の standalone 9体（test〜test7、cecily_001、noa_001）の出力・シーン・`CHARACTERS` 設定は **変更しない**。
- 旧3頭身資産（humanoid_v1、modular/body・face、charcter001〜007）は **このステップでは触らない・削除しない**。
- `build_rigged_character.py` の関数を流用するときは、**コピーせず共通モジュールへ切り出す**か import する。既存9体の出力が変わらないことを確認すること（再ビルドして GLB の差分なし、または目視で同一）。
- 生成物は新しいディレクトリ `assets/characters/v2/` 以下に置く（既存の `assets/characters/base/`（bbmodel 素体）と混同しないため）。

## 4. 出力（ディレクトリ構成）

```text
assets/characters/v2/
├─ profiles/standard.json          # プロファイル定義（下記）
├─ rigs/standard_v1.glb            # 基準骨格（rest pose 固定）＋素体の体メッシュ（ウェイト転写元）
├─ body/
│   ├─ base_standard_male_001/{model.glb, normalization.json}    # 首から下。standard 骨格・idle/walk/run 付き
│   └─ base_standard_female_001/{model.glb, normalization.json}
├─ face/                           # 顔の土台（坊主頭・目のくぼみあり）
│   ├─ human_male_001/{model.glb, normalization.json, eyes.json}
│   └─ human_female_001/{model.glb, normalization.json, eyes.json}
├─ eyes/
│   ├─ eye_plate.glb               # 目の板（左右）。位置は face の eyes.json で決める
│   └─ placeholder_{male,female}/  # 仮の目テクスチャ（open / closed、黒目マスク付き）
└─ head/                           # 1D: 既存キャラの頭（移行確認用）
    ├─ test2/{model.glb, normalization.json}
    ├─ test4/{model.glb, normalization.json}       # 1D
    └─ noa_001/{model.glb, normalization.json}     # 1D
```

### `profiles/standard.json`（例。値は素体001から決める）

```json
{
  "id": "standard",
  "version": 1,
  "bone_names": "build_rigged_character と同じ（Mixamo 系 + Cape1-3 / Tabard1-2）",
  "attachment_bones": ["Tail1", "Tail2", "Tail3", "WingL", "WingR", "HornSocket"],
  "neck_cut": { "z": 0.0, "radius": 0.0, "loop_vertices": 32 },
  "head_reference": { "chin_z": 0.0, "top_z": 0.0, "height": 0.0 },
  "body_chin_z": 0.0,
  "head_scale_pivot_bone": "Head"
}
```

- `neck_cut.z`: 首を切る高さ。首の最も細い位置付近（素体001で 0.86〜0.88）から、顎と鎖骨に掛からない高さを選ぶ。
- `neck_cut.radius`: 切り口を吸着させる円の半径（素体の首の断面から決める）。
- `head_reference.height`: 頭の基準サイズ（顎〜頭頂）。全ての頭はこの高さに等方スケールして正規化する。
- `body_chin_z`: 体側から見た顎の高さ。シートの基準値 B1（体の顎の高さ）を、この実測値で置き換える。

## 5. 作業

### 1A. standard 骨格の作成（Blender）

新規スクリプト `tools/asset_gen/character_pipeline/build_v2_parts.py`（名前は任意、既存命名に合わせてよい）。

1. 男性素体 `model_whole.glb` を読み込む（Blender 5.1、`-b --factory-startup`）。
2. 既存 `TEST_BONES` 系と同じボーン名・親子で、素体001に合わせたボーン位置を決める。**これを `standard` の rest pose として固定**し、以後の体・頭はこの骨格に合わせる。
   - 付属パーツ用ボーン（`Tail1-3`、`WingL/R`、`HornSocket`）を追加する。ウェイトは持たせない。
   - 左右対称にする（Tripo 原本の左右差は骨格に持ち込まない）。
3. 既存の `skin()`・`hand_weights()`・`chain_weights()`・`create_animations()` 相当の処理でウェイトとクリップ（idle / walk / run）を付ける。
4. `rigs/standard_v1.glb` と `profiles/standard.json` を出力する。
5. **女性素体**も同じボーン名・親子で載せる。
   - まず男性と同じ rest pose に合わせて試す。肩幅・腰幅・腕の長さの差で無理が出る場合（ウェイトの破綻、手や足の位置ずれ）は、ボーン名と親子は同じまま **rest pose だけ女性用（`standard_female`）に分けて**よい。どちらにしたかと理由を報告する。
   - クリップ（idle / walk / run）はボーン名で共有する。

### 1B. 体と顔の土台の切り分け（男女とも）

1. 素体メッシュを `neck_cut.z` で切断する。
2. 切り口の境界ループを、`neck_cut` の円（中心は首の断面中心、半径 `radius`、`loop_vertices` 点）に**吸着・再分割**する。体側・頭側とも同じ円にそろえ、組み合わせたときに頂点位置が一致するようにする。
3. 切り口は**蓋をしない**（開いたまま）。
4. **体**: 首から下。standard 骨格でスキン、idle/walk/run 付き → `body/base_standard_{male,female}_001/model.glb`
5. **顔の土台**: 首から上 → `face/human_{male,female}_001/model.glb`。同じ骨格名で **Neck と Head の2本にウェイト**を付ける。
   - 切り口から上へ一定距離（例: 首の長さの 6〜8割）は Neck→Head へなめらかに移行、それより上は Head 100%。
   - こうすることで Head ボーンを拡大しても切り口は Neck に固定され、首の上部だけが太くなる。
   - 頭の GLB にもスキンを含める（ボーン名で体の Skeleton に紐づけ直せるように）。
6. 頭を `head_reference.height` に等方スケールして正規化（素体の頭はそのまま基準になる）。
7. 各部品に `normalization.json`（standard, version, profile, source, source_sha256, neck_cut, scale など）を出力する。
8. テクスチャは原本の1枚を共有する（体と頭で同じ画像を参照してよい）。

### 1E. 顔の目のくぼみと目の板（男女とも）

設計書 §5.3 の仕様に合わせる。目は**立体の目玉ではなく、テクスチャを貼る板**。

1. **女性の顔**: くぼみの中にある既存の面（崩れた目の絵）を削除し、くぼみの形とまぶたの縁を整える。くぼみの底は閉じた面にする（穴を開けない、裏側が見えない）。鼻・口まわりの荒れは、目の作業の範囲で目立つものだけ整える。
2. **男性の顔**: 目は表面に描かれているだけなので、女性と同じ考え方で浅いくぼみを掘り、まぶたの縁を作る。元の目の絵（テクスチャ）は肌色で塗りつぶす。
3. くぼみの深さ・形は男女でそろえる（同じ目の板と、同じ作りのテクスチャを使えるように）。
4. **目の板** `eyes/eye_plate.glb`: 左右1枚ずつ。顔の丸みに合わせて少し曲げた板。UV は 0〜1 を1枚の目に使う。
5. 板はまぶたの縁より少し奥に置き、縁で板の端が隠れるようにする。位置・回転・大きさは顔ごとに `face/.../eyes.json` に書く（顔の土台は共通なので1回決めれば全キャラ同じ）。
6. 板は Head ボーンに追従させる（頭身調整の拡大にも追従）。
7. **仮の目テクスチャ** `eyes/placeholder_{male,female}/`: open（開いた目）と closed（閉じた目）の2種。白目・黒目・まつげを描き、黒目の部分は別のマスク画像（またはアルファ）にする。絵は仮でよい（本番の絵は別途用意する）。
8. Godot 用のシェーダー: マスク部分に `eye_color` を掛ける。表情は `expression`（open / closed）でテクスチャを差し替える。

### 1C. Godot 側の組み立てと頭身テスト

1. `scripts/character/v2/character_assembler_v2.gd`
   - 体 GLB を読み込み、その Skeleton3D を正とする。
   - 頭 GLB の MeshInstance3D を体の Skeleton3D の子に移し、`skeleton` を設定する。Skin の bind はボーン名で解決されることを確認する（されない場合はボーン名で再マップ）。
   - 既存 `rigged_character.gd` のトゥーン材質・前腕ねじれ処理と同じ見た目になるようにする。
2. `scripts/character/v2/head_scale_modifier.gd`（`SkeletonModifier3D`）
   - アニメーション適用後に Head ボーンのポーズへ等方スケール `head_scale` を掛ける。
   - 頭身から拡大率への換算: `head_scale = body_chin_z / ((目標頭身 - 1) * head_reference.height)`（シートと同じ式）。
3. テストシーン `scenes/dev/character_v2_head_ratio_test.tscn`
   - 素体の体＋頭を組み立てて表示。
   - UI: 男女の切り替え、頭身スライダー（4.5〜7.5、0.1刻み）、現在の頭の拡大率と全身の高さの表示、プリセットボタン（ドワーフ5 / 人間6 / エルフ7）、idle / walk / run 切り替え、頭の選択（顔の土台 / 1D の頭）、目の色（カラーピッカー）、まばたき（ボタンで open↔closed、または一定間隔で自動）。
   - カメラ: 正面・側面・ゲームの戦闘カメラ相当の3種を切り替え。
4. 撮影スクリプト（既存 `capture_rigged_character.gd` を参考）で次を `artifacts/character_v2/step1/` に保存:
   - 5 / 6 / 7頭身 × 正面・側面 × idle
   - 6頭身の walk の代表ポーズ
   - 首の切り口の接写（頭の拡大率 0.8 と 1.25）
   - 男女の顔のアップ（正面・斜め・横）× 目 open / closed × 目の色2種

### 1D. 既存キャラの頭の切り出しと差し替え

1. test2 / test4 / noa_001 の原本から、各キャラの首の高さ（`CHARACTERS` の `head_blend` / `head_full` を参考）で頭を切り出す。
2. 1B と同じ手順で、切り口を standard の `neck_cut` の円に吸着、Neck/Head ウェイト付与、`head_reference.height` へ正規化。
3. フードや高い襟が頭側に入る場合は、頭側に含めてよい（試作）。破綻する箇所は報告する。
4. テストシーンで頭を差し替え、頭身スライダーと組み合わせて確認する。

## 6. 完了条件

- [ ] `rigs/standard_v1.glb` と `profiles/standard.json` があり、骨格は左右対称、既存ボーン名と一致している。
- [ ] 体＋素体の頭を組み立てた状態が、元の `model_whole.glb` と見た目でほぼ一致する（頭の拡大率 1.0 相当時）。
- [ ] 頭身 5 / 6 / 7 の各状態で、idle・walk・run 中に首の切り口に隙間・段差・裏面の露出がない。
- [ ] 頭の拡大率 0.8〜1.25 の範囲で首の見た目が破綻しない（細すぎる・太すぎる場合は報告）。
- [ ] 男女とも、顔の目のくぼみが整い、目の板が横から見ても浮かず、正面・斜めで自然に見える。
- [ ] 目の色の変更と open / closed の切り替えができる。
- [ ] 女性素体が standard 骨格（または `standard_female` の rest）で idle / walk / run を問題なく再生できる。
- [ ] 1D の3つの頭が素体の体に載り、差し替えできる。
- [ ] 既存 standalone 9体の出力・動作が変わっていない（`verify_characters.gd` などの既存検証が通る）。
- [ ] 撮影画像が `artifacts/character_v2/step1/` にある。

## 7. 報告してほしいこと

1. `profiles/standard.json` の確定値（`neck_cut`、`head_reference`、`body_chin_z`）。→ シートの基準値（B1・B2）を更新する。
2. 素体001を人間6頭身にしたときの頭の拡大率（予想 約1.25）。
3. 頭の拡大率と首の見た目の関係（どこから不自然になるか）。
4. 1D で問題が出た頭（フード・襟・後ろ髪・ポニーテールなど）とその内容。
5. `build_rigged_character.py` から共通化した関数と、既存9体に影響がないことの確認方法。
6. Skin のボーン名解決（Godot）で追加の処理が必要だったか。
7. 女性素体を男性と同じ rest pose に載せたか、`standard_female` に分けたか、その理由。
8. 目のくぼみの深さ・目の板の大きさと位置（`eyes.json`）、横から見たときの見え方で気になる点。

## 8. このステップでやらないこと

- 体型のシェイプキー（slim / bulky / muscle）と装備ボディへの転写 → Step 2
- 肌・髪色マスク → Step 2
- 本番の目のテクスチャ（表情セット：半目・怒り目など）、眉の板 → Step 2
- 髪・耳・角のパーツ（Tripo で作る）→ Step 2 以降
- ドワーフプロファイル → Step 4
- JRPGWorldSample5（キャラクターエディタ）と CharacterRecipe → Step 3
- 既存9体の新方式への移行、旧3頭身資産の撤去 → Step 5
