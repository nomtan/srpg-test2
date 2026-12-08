# Character v2 Phase 2 - Step 1 — 作業報告

> 指示書: [character-v2-phase2-step1.md](character-v2-phase2-step1.md)
> 実施日: 2026-12-07

## 実行方法

```powershell
$B = 'C:\Program Files\Blender Foundation\Blender 5.1\blender.exe'
$G = 'C:\Users\nomur\Desktop\godot\Godot_v4.6.1-stable_win64_console.exe'
& $B -b --factory-startup --python tools/asset_gen/character_pipeline/build_v2_parts.py -- --only base                      # 骨格・男性の体と顔・profile（約1分）
& $B -b --factory-startup --python tools/asset_gen/character_pipeline/build_v2_parts.py -- --only base_standard_female_001   # 女性の顔（in-paint で約6分）
& $G --headless --path . --import
& $B -b --factory-startup --python tools/asset_gen/character_pipeline/verify_v2_parts.py                                   # 数値検証（V5）
& $G --path . --script res://tools/asset_gen/character_pipeline/capture_face_patterns.gd                                  # V2〜V4・V6・V8 → artifacts/character_v2/phase2_step1/
```

注意: `--only eyes` は目のテクスチャを作り直すので、手で直した目のテクスチャがある間は使わない。

## P0: 着手前の確認

1. `git log 24256e56..HEAD`：対象の6ファイル（`v2_eyes.py`、`build_v2_parts.py`、`verify_v2_parts.py`、`character_assembler_v2.gd`、`character_edit_screen.gd`、`profiles/standard.json`）にコミットはない（HEAD = `24256e56`）。作業ツリーには、`v2_eyes.py` のテクスチャ部分の未コミットの変更（SHARP_EYE など）と `placeholder_female` の PNG の変更があった。これらは触らずに残した（PNG は着手前とバイト一致）。
2. `verify_v2_parts.py`、`capture_character_v2.gd`、`capture_character_edit.gd` はすべて PASS。撮影した画像を `artifacts/character_v2/phase2_step1/before/{v2,edit}/`（64＋32枚）に保存した。

## 作ったもの・変えたもの

| ファイル | 内容 |
|---|---|
| `assets/characters/v2/face_patterns.json`（新規） | 目の色8色、大きさ4種、目つき5種、既定値（青・標準・標準） |
| `tools/asset_gen/character_pipeline/v2_eyes.py` | 配置のシェイプキー8本（`eye_{spacing,height,size,tilt}_{pos,neg}`）、`eyes.json` の `layout`（キーごとの板の変換） |
| `tools/asset_gen/character_pipeline/build_v2_parts.py` | `add_layout_keys` の呼び出し、`profiles/standard.json` の `eyes.layout` |
| `assets/characters/v2/face/human_{male,female}_001/` | `model.glb`・`eyes.json` を作り直し（テクスチャは変わっていない） |
| `tools/asset_gen/character_pipeline/verify_v2_parts.py` | V5（`check_eye_layout`、`LayoutProbe`） |
| `scripts/character/v2/character_assembler_v2.gd` | `set_face_pattern` / `get_face_pattern` / `set_eye_layout`、板のバインドの変更、**自動まばたき**（`auto_blink`、`blink_interval`） |
| `scripts/character_edit/character_edit_screen.gd` | 「顔」の欄（目の色・目の大きさ・目つき、目を閉じる、まばたき）、「顔」のカメラ、レシピの `face` |
| `tools/asset_gen/character_pipeline/capture_face_patterns.gd`（新規） | 検証と撮影 |
| `capture_character_edit.gd`、`scripts/dev/character_v2_head_ratio_test.gd` | 撮影が揺れないよう `auto_blink = false` |
| `docs/character/character-creator-design-v1.md` | §5.3、§7.1、§7.2 |

## 仕組み

- **顔の土台**：4つの内部パラメータ（間隔・高さ・大きさ・傾き）ごとに、正負2本のシェイプキー。作り直す領域（くぼみとまぶたのリング）の頂点だけが動く。実寸は `profiles/standard.json` の `eyes.layout`（間隔 ±4 mm、高さ ±3 mm、大きさ ±15%、傾き ±10°）。
- **目の板**：メッシュは作り直さず、`Skin` のバインドを `rest_inverse * M` にする。M = I + Σ wₖ (Tₖ T₀⁻¹ − I)。シェイプキーの線形な混ざり方と揃えるため、行列も線形に混ぜる。板のメッシュは「頭ID:左右」ごとに共有し、`Skin` だけ個体ごとに持つ。
- **パターン**：大きさと目つきの `layout` を足して ±1 に収める。色は虹彩の色だけを替える。
- **自動まばたき**：`blink_interval`（既定 2.0〜5.5 秒）の乱数の間隔で `blink()`。20% の確率で 0.3 秒後にもう1回。エディット画面の「まばたき」で切り替えられ、「目を閉じる」中は止まる。

## 指示書からの変更点とその理由

1. **くぼみの作り直し方**：キーごとに目の枠を顔の表面に置き直し、その位置で肌の曲面を当て直した（`aim`）。顔は曲面なので、枠をそのまま動かすだけでは、横や上に動かしたときに板の縁が見えたり、板と肌の隙間がなくなったりした。
2. **まぶたの外側のリングを全キーで固定**：内側のリングだけを外側に向けて補間する。固定しないと、女性の顔の継ぎ目の三角形が裏返った。
3. **男性の顔は動く幅を 0.6 倍（`layout_scale`）**：男性の顔は彫りが浅く、右目の目頭が鼻に近いので、全幅では目頭の余裕が足りなかった。`delete_r` を 1.75 や 2.0 に広げると境目がかえって悪くなったため、`delete_r` は 1.5 のまま（**`delete_r` は男女とも変更なし**）にして、動く幅を縮めた。男性では、同じパターンでも目の動きが女性の 60% になる。
4. **たれ目の傾きを −1.0 から −0.8 に**：男性の「大きめ＋たれ目」で、板の縁が正面から1点見えたため。
5. **V5 の「16通りの角（4パラメータすべて ±1）」は記録のみ**：どのパターンもこの範囲には届かない（大きさと目つきを足しても、4つ同時に端までは行かない）。大きさが＋の角では三角形が裏返るので、合否には入れていない。合否に使うのは、各パラメータ単独の ±1（8通り）と、全パターンの組み合わせ（20通り）。
6. **隙間を測る範囲は開口の内側だけ**：板の開口より外の部分は、目のテクスチャのアルファで透明なので、肌に近くても見えない。開口の外も含めた隙間（rim）と、斜めから見える縁の点の数は記録だけにした。
7. **裏返り・細い三角形は、外から見える面だけで判定**：男性のくぼみの奥（まぶたの下に隠れる面）には、作り直したときから潰れた三角形がある。正面・左右35°・上下25°のどこからも見えない面は除外した。

## 検証結果

| # | 結果 | 内容 |
|---|---|---|
| V1 | **合格** | `capture_character_v2.gd` の64枚：基準画像との差はすべて **1/255 以下**。エディット画面の32枚は、画面の左の欄に「顔」が増えたので一致しない。3D 部分も、同じ版で2回撮っても一致しない（アニメーションの時刻が揺れる。2回の差は最大 249/255）ため、画素の比較には使えない。見た目は同じことを目で確認した |
| V2 | **合格** | 男女 × 正面・斜め・真横で、大きさ×目つき 20通りのグリッドを撮った。板の縁がまぶたから出る・くぼみの底が見える・縁が浮くものはない。目の色8色の一覧も撮った |
| V3 | **合格** | 「大きめ＋つり目」で open / closed とまばたきを切り替えても、配置（`eye_layout`）と色はそのまま |
| V4 | **合格** | 男女交互に30体、ランダムなパターン：選択は混ざらない。板のメッシュ4つ（顔2種×左右で共有）、`Skin` 60、目のマテリアル30。メッシュは変更前（1体ごとに2つ）より少ない |
| V5 | **合格** | 下の表 |
| V6 | **合格** | 男女 × idle / walk / run × 頭身 5.0 / 7.5 × 首の細さ 0 / 1（「とても大きい＋離れ目」）で、板はくぼみに収まったまま。配置も保たれる（`follow_*.png`） |
| V7 | **合格** | `verify_v2_parts.py`（failures 0）、`capture_character_v2.gd`、`capture_character_edit.gd`、`capture_face_patterns.gd`（いずれも failures 0） |
| V8 | **合格** | 保存→リセット→読み込みで元に戻る。`face` のない古いレシピは既定の顔で読める。性別を替えても、体格プリセットを選んでも、選択は残る。知らない ID は既定値になる |

### V5 の数値（`verify_v2_parts.py`）

開口の隙間の目標は `PLATE_GAP`（1.5 mm）の半分（0.75 mm）以上。

| 顔 | ケース | 開口の最小の隙間 | 縁の最小の隙間（記録） | 正面から見える縁 | 斜めから見える縁（記録） | 裏返り | 最小の角度 |
|---|---|---|---|---|---|---|---|
| 女性 | 単独 ±1（8） | 1.59 mm | 0.61 mm | 0 | 最大 5 | 0 | 2.0° |
| 女性 | パターン（20） | 1.69 mm | 0.59 mm | 0 | 最大 6 | 0 | 2.0° |
| 女性 | 角（16、記録） | 1.57 mm | 0.05 mm | 0 | 最大 12 | 最大 21 | 0.9° |
| 男性 | 単独 ±1（8） | 1.69 mm | 0.01 mm | 0 | 最大 4 | 0 | 1.7° |
| 男性 | パターン（20） | 1.69 mm | 0.00 mm | 0 | 最大 4 | 0 | 1.7° |
| 男性 | 角（16、記録） | 1.01 mm | 0.00 mm | 0 | 最大 4 | 最大 22 | 0.6° |

- 作り直した直後（キーなし）の最小の角度：女性 2.0°、男性 1.7°。キーを混ぜても、単独とパターンではこれより細くならない。
- キーで動く頂点は、目の中心から最大 20.3 mm（女性）/ 20.8 mm（男性）の範囲だけで、作り直す領域（約 42 mm）の外は動かない。首の切り口も動かない。
- 男性の縁の隙間 0.00 mm は、開口の外の透明な部分が肌に触れているだけで、見える部分ではない（6. を参照）。

### V1 の途中で見つけた問題（修正済み）

作り直した後、顔のテクスチャ2枚（`basecolor`、`eye_patch`）の `.import` が、Godot の「3D で使われたら圧縮する」設定で、無圧縮から VRAM 圧縮（S3TC）に変わっていた。顔全体に 4×4 のブロック状の差（最大 41/255）が出ていた。`.import` を元の無圧縮に戻し、差は 1/255 以下になった。JPG 自体は変わっていない。顔を作り直したら、`.import` の `compress/mode=0` を確かめること。

## 画像（`artifacts/character_v2/phase2_step1/`）

| ファイル | 内容 |
|---|---|
| `grid_{male,female}_{front,oblique,side}.png` | 行：小さめ・標準・大きめ・とても大きい／列：標準・つり目・たれ目・離れ目・寄り目 |
| `colors_{male,female}.png` | 目の色8色（「大きめ＋つり目」） |
| `closed_{male,female}.png` | open と closed |
| `edit_{male,female}.png` | エディット画面（「顔」の欄、顔のカメラ） |
| `walk_{male,female}_xlarge_wide.png` | 歩きの途中 |
| `follow_{male,female}.png` | V6：行 idle / walk / run、列 頭身 5.0・首 0 / 5.0・1 / 7.5・0 / 7.5・1 |
| `before/{v2,edit}/`、`after/{v2,edit}/` | V1 の比較用 |

## 申し送り

- 男性の顔で動く幅を女性と揃えたい場合は、目頭の近くの肌（鼻の付け根）も作り直す領域に入れる必要がある。`delete_r` を広げるだけでは足りなかった。
- エディット画面の撮影（`capture_character_edit.gd`）は毎回結果が揺れるので、画素の回帰比較に使うなら、アニメーションの時刻を固定する必要がある（`capture_face_patterns.gd` の `_settle` のように）。
- パターンを足すときは `face_patterns.json` に追記するだけでよい。ただし大きさと目つきを足した結果が、4パラメータとも ±1 に収まるパターンだけが検証の対象（`verify_v2_parts.py` は json から全組み合わせを読む）。

---

## 追加（2026-12-08）: 目の種類・共通の眉・2列のパネル

SRPG の距離では目の大きさ・間隔の差がほとんど見えないため、エディット画面の「目の大きさ」「目つき」をやめ、「目の種類」から選ぶ方式にした。

### 変更内容

| 項目 | 内容 |
|---|---|
| 目の種類 | 標準・糸目・竜眼・魔族・魔眼・悪魔・渦巻き・星眼・白濁・異形・オッドアイ（キャラクターシートの①〜⑩。⑨は目の下の刻印なし） |
| 描き方 | `v2_eyes.py` の `EYE_TYPES` / `_type_textures` がプログラムで描く。まぶたと上まつげの線は女性の `SHARP_EYE` を使い、白目の色・瞳の大きさ・瞳孔（丸・縦長・小・なし）・模様（渦・星）・白濁を組み合わせる。閉じた目も同時に作るので、まばたきは全種類で効く |
| 出力 | `assets/characters/v2/eyes/types/<id>/`（男女共通）。`build_v2_parts.py --only eye_types` で作る（`placeholder_*` には触れない）。「標準」と「オッドアイ」は顔ごとの既存セット |
| 目の色 | 9色（「金」を追加）。瞳のマスクに色を付けるので、どの種類でも選べる（糸目・白濁は色の影響なし。異形は淡く付く） |
| オッドアイ | 右目だけ別のマテリアルにして `eye_color_odd`（「右目の色」の欄）を付ける。オッドアイ以外ではこの欄は押せない |
| 眉 | 男女共通の1種類（細い弓形、眉頭がやや太く眉尻へ細くなる）。`v2_eyes.py` の `BROW` を顔の表面に正面から投影して、顔のテクスチャと目のパッチの両方に描く。元の眉は `BROW_ERASE` の範囲で肌色と違う色の画素を塗りつぶしてから描く |
| パネル | 左に体（性別・プリセット・体格・肌の色・レシピ）、右に顔・アニメーション・表示。キャラクターは画面の中央 |
| レシピ | `face` は `{eye_type, eye_color, eye_color_odd}`。前の版のレシピ（`eye_size` / `eye_shape`）も読める（色は残り、種類は「標準」） |
| 目の配置のシェイプキー | 顔の土台には残してある。目の種類に `layout` を書けば使える（現在はどの種類も使っていない） |

### 検証

- `capture_face_patterns.gd`（出力 `artifacts/character_v2/eye_types/`）: failures 0。全種類のテクスチャセット、オッドアイの左右の色と専用マテリアル、閉じた目、色の切り替え、30体（板のメッシュ4・Skin 60・マテリアル 30＋オッドアイの数）、レシピ、目のない頭、自動まばたき、頭身・首・アニメーションでの追従。
- `verify_v2_parts.py`、`capture_character_v2.gd`、`capture_character_edit.gd`: すべて failures 0（眉が変わったので画像は前の基準とは一致しない）。
- 画像: `types_{male,female}_{front,oblique,closed}.png`、`colors_*.png`、`edit_*.png`、`follow_*.png`。

### 注意

- 顔の土台を作り直すと Godot が顔のテクスチャを VRAM 圧縮に切り替えることがあった。4つの `.import` を `compress/mode=0`、`detect_3d/compress_to=0`（自動検出を止める）にした。
- 女性の顔のこめかみ付近に、元のテクスチャの UV の継ぎ目に沿った薄い線が残る（作り直す前から見えていたもの）。眉の塗りつぶしでは消えない。気になる場合は、継ぎ目の外側（ガター）を塗り広げる処理が必要。

---

## 追加（2026-12-08）: 目の大きさを戻す

「目の種類」とは別に、「目の大きさ」を5段階で選べるようにした。上限は今の ±15% のままで、シェイプキーとモデルは作り直していない。

| 項目 | 内容 |
|---|---|
| 段階 | 小（−1）・やや小（−0.5）・標準（0）・やや大（+0.5）・大（+1）。`face_patterns.json` の `eye_size`。`layout` の `eye_size` を書いているだけなので、段階は json だけで増やせる |
| 実寸 | 女性は ±15%、男性は `layout_scale` によりその 0.6 倍（±9%） |
| 合成 | `EYE_LAYOUT_KINDS` に `eye_size` を追加。目の種類の `layout` と足して ±1 に収める（今はどの種類も `layout` を持たないので、大きさの値がそのまま使われる） |
| 画面 | 「目の種類」の下に「目の大きさ」の5ボタン。配置のシェイプキーがない頭では押せない |
| レシピ | `face.eye_size`（既定 `standard`）。前の版のレシピの `eye_size: "large"` は、そのまま「大」として読める |
| 検証 | `capture_face_patterns.gd` に、各段階のシェイプキーの重み・種類と色が変わらないことのチェックと、`sizes_{male,female}.png`（標準の正面・斜め・閉じ目、竜眼の正面）の撮影を追加。failures=0。±1 単独は `verify_v2_parts.py` の V5 で合否に入っている範囲 |
