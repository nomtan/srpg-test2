# Character v2 Step 1 — 作業報告

> 指示書: [character-v2-step1.md](character-v2-step1.md)
> 実施日: 2026-12-06

## 実行方法

```powershell
$B = 'C:\Program Files\Blender Foundation\Blender 5.1\blender.exe'
$G = 'C:\Users\nomur\Desktop\godot\Godot_v4.6.1-stable_win64_console.exe'
& $B -b --factory-startup --python tools/asset_gen/character_pipeline/build_v2_parts.py      # 生成（--only base test2 … で一部だけ）
& $G --headless --path . --import
& $B -b --factory-startup --python tools/asset_gen/character_pipeline/verify_v2_parts.py     # 数値検証
& $G --path . --script res://tools/asset_gen/character_pipeline/capture_character_v2.gd     # 撮影 → artifacts/character_v2/step1/
```

テストシーン: `scenes/dev/character_v2_head_ratio_test.tscn`

## 作ったもの

| ファイル | 内容 |
|---|---|
| `tools/asset_gen/character_pipeline/build_v2_parts.py` | standard 骨格、体と頭の切り分け、1D の頭の切り出し |
| `tools/asset_gen/character_pipeline/verify_v2_parts.py` | 骨格の対称性・ボーン名、rest の一致、ウェイト、首の継ぎ目の隙間、原本との一致を検証 |
| `tools/asset_gen/character_pipeline/capture_character_v2.gd` | 撮影（31枚） |
| `scripts/character/v2/character_assembler_v2.gd` | 体＋頭の組み立て（`rigged_character.gd` を継承：トゥーン材質、前腕ねじれ、クリップ） |
| `scripts/character/v2/head_scale_modifier.gd` | Head ボーンの等方スケール（SkeletonModifier3D）、頭身⇔拡大率の換算 |
| `scripts/dev/character_v2_head_ratio_test.gd` / `scenes/dev/character_v2_head_ratio_test.tscn` | 頭身スライダー、拡大率スライダー、プリセット、idle/walk/run、頭の選択、正面/側面/戦闘カメラ |
| `assets/characters/v2/` | profiles / rigs / body / head（指示書の構成どおり） |

## 1. profiles/standard.json の確定値

| 項目 | 値 | 備考 |
|---|---|---|
| `neck_cut.z` | **0.855** | 顎（0.866）の 1 cm 下、鎖骨（0.835）の 2 cm 上。この高さで首は1本のループ |
| `neck_cut.centre` | **(0, 0.023)** | Blender の x, y。Godot では z = −0.023 |
| `neck_cut.radius` | **0.035** | 実測 0.0345（0.029〜0.039） |
| `neck_cut.loop_vertices` | 32 | |
| `head_reference` | chin_z **0.866** / top_z **1.0** / height **0.134** | 素体は 7.46頭身 |
| `body_chin_z` | **0.866** | シートの B1 をこの値に |
| `head_scale_pivot_bone` | `head` | 書き出し名。Head ボーンの根元は顎の高さ（0.865） |

→ シートの B1 = 0.866、B2（頭の基準高さ）= 0.134。

## 2. 人間6頭身の拡大率

**1.293**（予想 約1.25）。素体が 7.46頭身で、予想（7.4）より少し小顔なため。

| 頭身 | 拡大率 | 全身の高さ（素体比） |
|---|---|---|
| 7（エルフ） | 1.077 | 1.010 |
| 6（人間） | 1.293 | 1.039 |
| 5（ドワーフ） | 1.616 | 1.083 |

## 3. 拡大率と首の見た目

- 継ぎ目（切り口のループ）は Neck 100% なので、**どの拡大率・どのクリップでも隙間は 0**（数値検証: idle/walk/run の全フレーム × 拡大率 0.8/1.0/1.25/1.62 で最大 0.0002 mm）。
- **0.8〜1.3**: 自然。1.25 で首の上部（耳の下〜うなじ）がやや太くなる程度。
- **1.45〜**: うなじに段（ふくらみ）が見え始め、首の上部が急に太い「猪首」になる。
- **1.62（5頭身）**: うなじの段と顎下の伸びがはっきり分かる。→ 5頭身は standard の頭の拡大でなく **dwarf プロファイル（短い体）で作るべき**。
- 0.8 は問題なし（首の上部が少し細くなるだけ）。
- 画像: `neck_scale{0.80,1.25,1.45,1.62}_{front,side}_{idle,run}.png`

## 4. 1D の頭（test2 / test4 / noa_001）

3つとも素体の体に載り、テストシーンで差し替えできる。継ぎ目の隙間は 0。問題点:

| 頭 | 問題 |
|---|---|
| **test2**（フード） | 首はフードの内側の短い突起（半径 0.028、z 0.805 で閉じている）しかない。フードの下端（半径 約0.056）は首と別の開いたループとして頭側に残り、**肩の上に浮いて見える**（内側から背景が見える）。首の突起は細いので吸着で 26 mm 広げている |
| **test4**（後ろ髪・髪の房） | 最も素直。首の両脇・後ろの髪の房が切断高さで水平に切れて、**毛先が切り口のまま**（9本の小ループ）。正面・側面では目立たない |
| **noa_001**（高い襟） | 首が襟と一体（襟の筒が首）。襟の下端を首の円に吸着したため、**襟が首に向かってすぼまる**形になる（最大 32 mm 補正）。左肩当ての上端が切断高さを超えるので除外した |
| 共通 | **頭の大きさを顎〜頭頂（髪込み）で正規化**しているため、髪のボリュームがある頭ほど顔が小さくなる（test2 0.77倍、test4 0.81倍、noa 0.76倍）。顔の大きさをそろえるなら、顎〜目（または耳の上端）で正規化する方がよい |
| 共通 | 肌の色が頭と体で違う（Step 2 の肌マスクで対応予定） |

## 5. build_rigged_character.py からの流用と既存9体への影響

- `build_rigged_character.py` は **変更していない**。`import build_rigged_character as brc` で次を呼んでいる:
  `clean_mesh`、`skin`（`hand_weights`・`chain_weights` を含む）、`bake_fists`、`create_animations`（`CLIPS` / `idle` / `gait`）、`apply_pose`、`smoothstep`、`EXPORT_NAMES`、`import_source`（1D の頭）。`build_enemy.build_armature` / `segment_distance` も同様。
- 既存9体への影響がないことの確認:
  - `git diff` で `build_rigged_character.py`・`build_enemy.py`・`assets/characters/standalone/`・`scenes/characters/standalone/`・`rigged_character.gd`・`forearm_twist.gd` に差分なし（`noa_001` の `.jpg.import` は作業前からの変更）。
  - `verify_characters.gd`: 367 PASS / 0 FAIL。

### 既存9体の不具合（今回は直していない）

**standalone 9体の GLB は walk / run が静止ポーズ（rest）になっている**。Blender 5.1 ではボーン名の変更が「その時割り当て中のアクション」（idle）のチャンネルにしか反映されず、walk / run は旧ボーン名のまま書き出され、glTF 書き出し時に `Animation target pose.bones[...] not found` の警告が出る。Godot で test2 の walk / run を再生しても脚が動かないことを確認済み。ゲーム内の歩行は SwordGait などの手続きクリップを使っているため気づかれていない可能性がある。

v2 では `build_v2_parts.rename_bones()` で全アクションのチャンネルを書き換えて解消した（walk / run が動くことを Godot で確認）。既存9体に同じ修正を入れると出力が変わるため、このステップでは手を付けていない。直すなら `build_rigged_character.export()` に同じ処理を入れて9体を再ビルドする。

## 6. Skin のボーン名解決（Godot）

**追加の処理は不要だった**。Godot 4.6 の glTF インポートで Skin の bind にボーン名が入っており（4つの頭すべて `bind_report = "name"`）、頭の MeshInstance3D を体の Skeleton3D の子に移して `skeleton` を設定するだけで正しく追従した。念のため `character_assembler_v2.gd` に、名前のない bind があればボーン名で付け直す処理を入れてある（Skin を複製してから変更）。

## 完了条件の確認

| 条件 | 結果 |
|---|---|
| rig と profile があり、骨格は左右対称、既存ボーン名と一致 | ✅ 対称（差 1.5e-7）、standalone のボーン42本＋付属6本 = 48本 |
| 体＋素体の頭が model_whole.glb とほぼ一致（拡大率 1.0） | ✅ 原本の表面までの距離: 平均 0.025 mm、99% 0.66 mm、最大 5.2 mm（首の吸着部分）。手は拳を rest に焼き込んでいるため比較から除外 |
| 5/6/7頭身 × idle/walk/run で切り口に隙間・段差・裏面なし | ✅ 隙間 0（数値）、撮影でも段差なし |
| 拡大率 0.8〜1.25 で首が破綻しない | ✅（1.45 以上で不自然、上記3） |
| 1D の3つの頭が載り、差し替えできる | ✅（見た目の問題は上記4） |
| 既存 standalone 9体の出力・動作が変わっていない | ✅（walk / run が元から静止している件は上記5） |
| 撮影画像が `artifacts/character_v2/step1/` にある | ✅ 31枚（`artifacts/` は .gitignore 対象） |

## 補足

- 体・頭の GLB はそれぞれテクスチャを埋め込んでいる（素体の体と頭は同じ画像の複製）。共有したい場合は Step 2 以降で外部テクスチャ参照に変える。
- 戦闘カメラは `camera_controller.gd` と同じ正投影・斜め上約44°・最大ズーム時の size 12。

## 追加: キャラクターエディット画面（2026-12-06）

- シーン: `samples/JRPGCharacterEdit.tscn`（`Turntable/Character` に v2 素体を1体配置）、スクリプト: `scripts/character_edit/character_edit_screen.gd`
- 調整項目: 頭身（5.0〜7.5）、身長（0.85〜1.15倍、m 表示）、細さ / 太さ / 筋肉（体のシェイプキー `slim` / `bulky` / `muscle`、0〜100%）
- プリセット（標準・細身・がっしり・筋肉質・太め・ドワーフ風・エルフ風）、待機 / 歩く / 走る、全身 / 上半身、ドラッグ回転・ホイールズーム、ランダム・リセット、レシピの保存 / 読み込み（`user://character_edit/recipe.json`）
- シェイプキーは `build_v2_parts.py` で素体の体に生成。骨の軸から外向きに、スキンウェイトで部位ごとの量を決めて押し出す（手・足・首は動かさず、首の切り口は 0 mm）。法線方向だと服の裾がトゲ状に乱れたため軸方向にした
- 撮影: `capture_character_edit.gd` → `artifacts/character_edit/`

## 追加: 女性素体と性別の選択（2026-12-07）

- 原本: `assets/characters/tripo/base/standard_female/001/model.glb`（上書きしない）
- 出力: `assets/characters/v2/body/base_standard_female_001/`、頭は `assets/characters/v2/face/human_female_001/`
  （`build_v2_parts.py -- --only female base_standard_female_001`。当初の `head/base_standard_female_001` は下の 1E で顔の土台に移した）
- **骨格は男性と共通**（standard の rest pose 1つ）。腕の高さ・股下・脚は男性と数 mm 以内で一致したため、変形は2点だけ:
  - 首: 女性は首が低く細い（肩の上端 .825〜顎 .853、半径 .022）。z .80〜.843 を上へ最大 12 mm 伸ばし、切断高さ .855 を顎の下に合わせた
  - 手（2026-12-07 修正）: 女性の手は手のひらが短く指が長い（指の付け根 .418、男性 .442）うえ、腕全体が骨の軸より約 1 cm 後ろにある。当初は手首より先を一律 1.14 倍しただけで、指が関節でない所で折れ、親指・小指も崩れていた。次のように直した:
    - 腕を骨の軸まで前へ寄せる（最大 1 cm）
    - 手首・指の付け根・指先をそれぞれ骨格の Hand / Fingers1 / 指先に合わせる区分変形
    - 親指は手のひらと一緒に伸ばさず平行移動のみ（伸ばすと曲げた指の先まで届いた）
    - 小指は男性より長く、1関節の Pinky ボーンでは拳から棒状に飛び出したため、根元側へ 0.72 倍に縮める
    - 手のひらの縁が男性より後ろにあり、共通の小指の範囲（y > .048）に入って小指と一緒にめくれたため、女性は y > .051 から小指とする
    - 拳の握り（指の曲げ量・親指の向き）は男性と同じ
- 頭は 1D の頭と同じ手順で切り出し（切断 .843、顎 .853、拡大率 0.912）。男性の体にも載る
- **首の太さ `neck_thin`**: 女性の首（半径 .024）を共通の切り口の円（.035）にそのまま吸着すると、継ぎ目に輪状のふくらみが出た。全ての体と頭（既存の頭も含む）にシェイプキー `neck_thin` を追加し、切り口を半径 .024 の円へ**全部品で同じだけ**縮めるようにした。頭は体と同じ値を取るので（`character_assembler_v2.gd`）、どの体×頭でも継ぎ目は閉じたまま。女性の体は既定値 1（`normalization.json` の `neck_thin_default`）、男性は 0
  - 既存部品は再ビルドしたが、変化はシェイプキーの追加だけ（rig と normalization.json はバイト単位で同一）
- エディット画面: 「性別」（男性 / 女性）を追加。切り替えると体と頭が入れ替わり、頭身・身長・体格・肌の色・再生中のクリップは引き継ぐ。首は新しい体の既定値に戻る。「首の細さ」スライダーを追加。レシピに `sex` と `neck_thin` を保存
- 検証: `verify_v2_parts.py` を男女の体 × 全ての頭に拡張（継ぎ目の隙間: 全クリップ × 拡大率で 0.0002 mm 以下、`neck_thin` 1 で 0 mm）。`capture_character_edit.gd` に女性の撮影とチェックを追加（失敗 0）
- 未対応: 身長の初期値は男女同じ（6頭身で 1.92 m）。女性向けのプリセットや身長の既定値は必要なら別途

## 追加: 顔の土台と目（1E、2026-12-07）

### 構成

| ファイル | 内容 |
|---|---|
| `assets/characters/v2/face/human_{male,female}_001/` | 顔の土台（素体の頭）。`model.glb`、`normalization.json`、`eyes.json`。旧 `head/base_standard_{male,female}_001` は削除（`head/` には 1D の頭だけが残る） |
| `assets/characters/v2/eyes/eye_plate.glb` | 目の板 EyeL / EyeR（楕円、少し曲げた板、UV 0〜1） |
| `assets/characters/v2/eyes/placeholder_{male,female}/` | 仮テクスチャ `open.png` / `closed.png` と虹彩マスク `open_mask.png` / `closed_mask.png` |
| `assets/characters/v2/eyes/eye_plate.gdshader` | 無光源・アルファ切り抜き。`eye_color`（マスク部分だけ着色）、`expression`（テクスチャ差し替え）、夜の色 |
| `tools/asset_gen/character_pipeline/v2_eyes.py` | くぼみの作り直し、目の周りのテクスチャ、板と仮テクスチャの生成（`build_v2_parts.py` から呼ぶ。`--only eyes` で板とテクスチャだけ） |

- Godot（`character_assembler_v2.gd`）: 顔の土台を選ぶと板を2枚、体の Skeleton3D の子として作る。全頂点を Head ボーン 100% にスキンしているので、`HeadScaleModifier` の拡大・アニメーションにそのまま追従する（BoneAttachment は使わない）。`set_eye_color()` / `set_eye_expression("open"|"closed")` / `blink()`
- テストシーン: 性別（男性 / 女性）、頭の選択（顔の土台 → 1D の頭の順）、目の色、開 / 閉 / まばたき / 自動まばたき（約3秒おき）、顔のカメラ（正面・斜め・横）
- キャラクターエディット画面の頭も顔の土台（`human_male_001` / `human_female_001`）に切り替えた

### 目のくぼみ（男女共通の作り方）

1. 目の中心・向き・傾き（`v2_eyes.FACES`）から目の座標系を決め、周囲 3 cm の**外から見える**頂点に2次曲面をあてはめて「目がなかった場合の肌」を推定する（女性の頭は内側に別の殻があるので、外から光線を当てて隠れた面を除外）
2. 目の周りを短い円柱で削除（男性 半径 1.5、女性 2.0 ×開口。女性の崩れていた元のくぼみはここで消える）
3. 開口（楕円）から削除境界まで、肌の曲面に沿ってまぶたのリングを張り、縁を 0.3 mm 内側へ巻き込む
4. 縁の内側に袋状のくぼみ: 縁の 0.8 mm 奥 → まぶたの下で半径 1.42 まで広がる（板の 0.7 mm 手前〜0.5 mm 奥）→ 板の 1.6 mm 奥で底（中心は板の 2 mm 奥）。どのリングも肌から 0.8 mm 以上内側に収める。底は閉じている
5. 新しい面には専用のテクスチャ（1024²、左目が上半分・右目が下半分）を焼き、元の目の絵の部分は周りの肌の色で塗りつぶす。男性の元のテクスチャの目も同じ処理で肌色にした（元の UV が細かく分かれているため、元のテクスチャのまま UV を張る方法では縞や欠けが出た）

### §7-8: くぼみの深さ・板の大きさと位置・横から見た印象

開口: a = 0.013、b = 0.0072（高さ 1.0 の素体で 26.0 × 14.4 mm、6頭身・1.92 m では約 50 × 28 mm）。

| | 男性 左 | 男性 右 | 女性 左 | 女性 右 |
|---|---|---|---|---|
| 目の中心（Blender） | (.0221, −.0415, .9311) | (−.0214, −.0402, .9311) | (.0236, −.0242, .9245) | (−.0236, −.0256, .9245) |
| 向き（法線） | (.53, −.85, .00) | (−.52, −.85, −.05) | (.56, −.81, −.18) | (−.54, −.81, −.22) |
| 板の中心の深さ（肌の推定面から） | 1.27 mm | 1.03 mm | 0.14 mm | 0.16 mm |
| 削除境界（開口比） | 1.52〜2.88 | 1.40〜2.22 | 1.92〜2.92 | 1.71〜2.97 |
| 板と顔の最小距離 | 0.58 mm | 0.22 mm | 0.62 mm | 0.61 mm |

- 板: 開口の **1.3倍**（33.8 × 18.7 mm）。横に `0.3·a·U²`、縦に `0.1·a·V²` だけ奥へ曲げる。まぶたの縁の真下では縁から 1.5 mm 奥。くぼみの底は板の 2 mm 奥
- 板の位置は `eyes.json` の `sides.{left,right}.transform_blender` / `transform_godot`（板のローカル → 頭、列が板の X・Y・Z に a 倍を掛けたもの、原点が板の中心）
- 検証（`verify_v2_parts.py`）: 顔の穴は首だけ、目の周りは Head 100%、板は顔から 0.2 mm 以上離れている、板の縁は正面・左右 35°・上下 25° から見えない、板の中央は正面から全部見える → 4枚とも PASS
- **横から見た印象**: 板の縁や袋の内側（肌色）は見えない。板は開口のすぐ奥にあり、横・斜めから見ても目が「描いた絵」ではなく少し奥まった目に見える
- **気になる点**:
  - 素体の顔は目の外側で急に後ろへ回り込む（向きが正面から約 32° 外向き）。男性の右目の外端では元の肌が板の高さより奥にあり、板の外端と肌の距離が 0.22 mm しかない（検証のしきい値は 0.2 mm）。板をこれ以上大きくする・浅くするには、外端だけ曲げを強くする左右非対称の板か、顔ごとの板が必要
  - 曲げを 0.36 まで強くすると外端は余裕ができるが、深く回り込んだ板の端が横 35° から開口越しに見えるようになる。0.3 は両者の折り合い
  - 女性の板の中心は肌の推定面から 0.14 mm と浅い（縦の曲げで中心が前に出る）。正面ではまぶたと板がほぼ同じ面に見え、のっぺりした印象はない
  - 男性: 元のテクスチャの目尻の描線が、眉の近くにわずかに残る（眉を消さないように塗りつぶし範囲を絞ったため）。目の周りに薄い色むらがある
  - 女性: 鼻・口は元のまま。左右の目で元の形が少し違う（削除境界の差）
  - 板の仮テクスチャのまつげは板に描いているので、閉じ目ではまぶたの縁に沿った線として見える
  - （2026-12-07 追記）女性の仮テクスチャを参考画像に合わせて描き直した（`v2_eyes.SHARP_EYE`）: 目頭が低く尖った切れ長、目尻の上がった形、目尻へ太くなる上のアイラインと跳ね上げ、目尻側だけの細い下まぶたの線、上下が少し隠れる大きめの虹彩、縦長の瞳孔、ハイライト2つ。開口（共通の楕円）の内側に収まるようにしてあるため、跳ね上げは参考画像より短い

### 撮影

`artifacts/character_v2/step1/`（全 64 枚、うち顔 30 枚）:
- `face_{male,female}_{front,oblique,side}_{open,closed}_{blue,amber}.png`（24 枚）
- `face_{male,female}_ratio{5,7}_front.png`（板が頭の拡大に追従することの確認）、`face_{male,female}_walk_oblique.png`

### 検証結果（2026-12-07）

| 検証 | 結果 |
|---|---|
| `verify_v2_parts.py` | failures 0（目の検証を含む。穴の数は glTF の UV 継ぎ目で分かれた頂点を位置でつないでから数える） |
| `capture_character_v2.gd` | failures 0 |
| `capture_character_edit.gd` | failures 0 |
| `verify_characters.gd`（既存9体） | 367 PASS、`CHARACTER_BATCH_VALIDATION: PASSED` |
| 再ビルド後の rig・体 | コミット済みのものとバイト単位で同一（目の処理は顔のマテリアルを複製してから行う） |
