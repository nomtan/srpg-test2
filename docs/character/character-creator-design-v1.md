# Ashen Vow キャラクター制作・エディット設計 v1（5.5頭身）

> ステータス: 設計案（2026-12-06）。実装前。
> 前提: 3頭身（humanoid_v1 / Body+Face modular）は廃止し、5.5頭身の standalone 系に一本化する。
> 3D モデル生成は **Tripo Studio（Web）** で行う。Tripo API は当面使わない。

---

## 1. 目的

- 5.5頭身キャラクターを **頭とボディに分離** し、組み合わせで量産できるようにする。
- 種族（人間・エルフ・ドワーフ・悪魔・獣人…）、ボディのデザイン（鎧・服）、体格（身長・横幅）、顔を UI から選び、キャラクターを作成できるエディタを `samples/JRPGWorldSample5.tscn` に作る。

## 2. 現状（2026-12 時点）

| 項目 | 内容 |
|---|---|
| 原本 | `assets/characters/tripo/characters/<id>/model.glb`（一体型、静的メッシュ、材質1つ、Tポーズ） |
| リグ付与 | `tools/asset_gen/character_pipeline/build_rigged_character.py`（Blender） |
| 出力 | `assets/characters/standalone/<id>/model.glb`（骨格・idle/walk/run 付き） |
| 実行時 | `scripts/character/rigged_character.gd` + metadata（`sword_grip_blade` など）で `SwordCombat` が動作 |
| 配置 | `JRPGWorldSample2/4.tscn` の `StandaloneLineup`（scale 1.85）。`JRPGWorldSample3.tscn` は旧3頭身のみ |
| 対象 | test〜test7、cecily_001、noa_001（9体） |

**課題**: ボーン名・布チェーン・クリップは共通だが、**ボーン位置はキャラごとに手入力**（`TEST2_BONES` など約50行/体）。首・腰の高さがキャラごとに違うため、頭の付け替えや体型シェイプキーの共有ができない。

| | Hips | Neck | Head |
|---|---|---|---|
| test | .47 | .74 | .79 |
| test2 | .48 | .75 | .805 |
| test7（ドワーフ） | .30 | .71 | .76 |
| cecily_001 | .50 | .80 | .845 |

（Blender 座標・身長 1.0 換算、単位 m）

## 3. 骨格プロファイル

体のつくり（脚の長さ・胴の比率）で少数に分ける。**種族ごとには分けない**。

| プロファイル | 対象種族 | 基準 |
|---|---|---|
| `standard` | 人間・エルフ・悪魔・獣人（蹠行脚） | test2 系の5.5頭身 |
| `dwarf` | ドワーフ | 短脚・長胴・幅広（test7 系） |
| `large`（将来） | 大型の悪魔・獣人など | 必要時に追加 |

ルール:
- 全プロファイルで **ボーン名は共通**（現行の Mixamo 系名）。計算クリップ・`SwordCombat`・武器グリップを共有する。
- 各プロファイルの **rest pose は1つに固定**。キャラごとのボーン手入力は廃止し、メッシュ側を骨格へ正規化する。
- 付属パーツ用のボーン/ソケットを最初から含める: `Tail1-3`、`WingL/R`、`HornSocket` など。使わない種族では空。
- 布チェーン（`Cape1-3`、`Tabard1-2`）は現行どおり維持。
- 武器関連 metadata（`sword_grip_blade`、`sword_walk_swing`、`sword_walk_wrist`）は **キャラ単位からプロファイル単位** へ移す。
- エルフ = standard + 細身の体格初期値。獣人の趾行脚（かかとが浮く脚）は別プロファイル扱い。

## 4. 部品構成

| 部品 | 単位 | 内容 | 用途 |
|---|---|---|---|
| **素体** | プロファイル × 性別 | 下着程度・丸坊主の仮頭・規定Tポーズ | 骨格基準、ウェイト・シェイプキーの転写元。ゲーム内では非表示 |
| **ボディ（装備）** | プロファイル × 性別 × デザイン | 鎧・服を着た全身（仮頭は切り落とす） | UI「ボディのデザイン」 |
| **頭（髪込み）** | 種族 × デザイン | エルフ耳・角・獣耳・ひげは頭に含める | UI「顔の選択」 |
| **付属パーツ** | 種族 | 尻尾・翼・大きな角など体から離れるもの | 種族選択で自動装着 |
| **布装備** | 任意 | マントなど | 体格変更で破綻させないため胴体から分離 |

髪の分離（髪型だけの差し替え）は v1 では行わず、頭（髪込み）を1部品とする。

## 5. 接続規格

### 5.1 首
- プロファイルごとに **首の切断高さと切り口半径を固定**。
- 正規化スクリプトで切り口の境界ループを規定の円に吸着させ、どの頭×ボディでも隙間を出さない。
- ボディ側 = 首の付け根まで、頭側 = そこから上。高い襟・フードはボディ側に持たせて継ぎ目を隠す。
- 現行の `head_blend` / `head_full`（各キャラで調査済みの首境界）を切断位置決めの参考にする。

### 5.2 肌色・髪色
- Tripo のテクスチャは肌色が焼き込みで、頭とボディで色差が出る・悪魔などの肌色に変えられない。
- 正規化時に **肌マスク**（頂点カラーまたは第2UV）を生成し、shader で `skin_color` を指定できるようにする。色による自動判定＋手修正。
- 髪色も同じ仕組み（`hair_color` マスク）。

## 6. 体格

| 項目 | 方法 | 範囲の例 |
|---|---|---|
| 身長 | 全体を等倍スケール。頭のみ一部逆補正して頭身を維持 | 0.9〜1.1 |
| 横幅・筋肉 | 素体のシェイプキー `slim` / `bulky` / `muscle` | 0〜1 |
| 種族差 | 種族ごとの初期値と範囲（races.json） | ドワーフは幅広、エルフは細め |

ルール:
- ボディ（装備）のシェイプキーは素体から Blender で自動転写する（服・鎧も一緒に変形）。
- **シェイプキーで首の切り口を動かさない**（頭が浮くため）。
- 脚の長さだけ変えるなど部分スケールは歩行で足が滑るため v1 では入れない。

## 7. データ構造と Godot 側の構成

### 7.1 CharacterRecipe
```text
CharacterRecipe (.tres / JSON)
  id, display_name
  race_id          # → rig_profile, 付属パーツ, 体格範囲
  sex              # male / female
  outfit_id        # ボディ（装備）
  head_id
  height           # 0.9〜1.1
  shape            # { slim, bulky, muscle }
  skin_color, hair_color
```

### 7.2 登録データ
- `races.json`: rig_profile、使える頭、付属パーツ、肌色候補、体格の初期値・範囲
- `outfits/`: プロファイル × 性別ごと
- `heads/`: 種族ごと

UI は種族を選んだ時点で候補を絞り込む。

### 7.3 CharacterAssembler v2
```text
1. race → rig_profile の基準骨格 (Skeleton3D) を生成
2. outfit の MeshInstance3D を同じ Skeleton に紐づけ（ボーン名・rest 共通のため再スキン不要）
3. head を Head ボーンへ装着（FaceSocket 方式を流用）
4. 付属パーツ（尻尾・翼）をボーンへ
5. blend shape 値・身長スケール・肌/髪色を設定
```

### 7.4 JRPGWorldSample5（キャラクターエディタ）
- 回転プレビュー台、左に UI: 種族・性別 → ボディ → 顔 → 体格スライダー → 肌色・髪色
- アニメ再生ボタン（idle / walk / 攻撃）
- レシピの保存・読み込み、ランダム生成
- 保存したレシピは `StandaloneLineup` やユニット生成でそのまま使えるようにする
- 参考: `tools/character-editor`（Next.js、旧 bbmodel 素体用）のレシピ/スロット/Variation Generator の考え方。形式のみ参考にし、エディタ本体は Godot 内に作る。

## 8. Tripo Studio 制作ガイド

### 8.1 共通ルール
- **ポーズ固定**: 腕は水平のTポーズ、手のひら下向き、指はそろえる、脚は肩幅程度に軽く開く、正面向き、武器なし。
- **陰影を描き込ませない**（均一ライティングの色。焼き込み影は避ける）。肌はなるべく素の色。
- ボディ（装備）は **素体の正面・側面・背面画像を基準にマルチビュー生成** する。テキストのみだと体型が毎回変わる。
- 生成後のずれは正規化（胴体中央の最上点・首・足首の断面で合わせる。旧 `landmarks_v1` の考え方）で吸収する。

### 8.2 最初の1体: 素体 standard / 男性 / 人間
| 項目 | 指定 |
|---|---|
| 頭身 | 5.5頭身（test2 と同等） |
| 比率目安（身長 1.0） | 股下≒.47〜.48、首の付け根≒.75、顎≒.80〜.82、頭頂 1.0 |
| 服装 | 体に密着した無地のインナー（ボディスーツ程度）。装飾なし |
| 頭 | 丸坊主・無表情の仮頭（後で切り落とす） |
| 体型 | 標準的な体格（細身でもマッチョでもない） |
| 素足 or 薄い靴 | 足首の形が分かるもの |

プロンプト例（英語）:
```text
full body 3D character, stylized anime proportions, 5.5 heads tall, adult human male,
neutral average build, plain skin-tight grey bodysuit, bald head, neutral face,
strict T-pose, arms horizontal, palms facing down, fingers together, legs slightly apart,
facing front, no weapon, no accessories, flat even lighting, no baked shadows
```

保存先（原本、上書き禁止）:
```text
assets/characters/tripo/base/standard_male/001/model.glb
```

### 8.3 確認チェックリスト
- [ ] 頭身が test2 と同程度（並べて比較）
- [ ] Tポーズの腕が水平・左右対称に近い
- [ ] 首が服・髪で隠れていない（切断位置を決められる）
- [ ] 脇・股の間が埋まっていない
- [ ] テクスチャに強い影が焼き込まれていない

## 9. 移行フェーズ

1. **standard 骨格の固定**: test2 を「ボディ＋頭」に分割して組み立て直し、現行 test2 と同じ見た目・動きになることを確認。
2. **素体**: standard × 男女を Tripo Studio で作成。シェイプキー付与、ボディへの転写、肌マスク。
3. **エディタ**: JRPGWorldSample5（ボディ2種 × 頭2種程度で動作確認）。
4. **種族拡張**: エルフ・悪魔・獣人の頭と付属パーツ、`dwarf` プロファイル（test7 を移行）。
5. **移行と撤去**: test〜noa を新方式へ。Sample3 を standalone 系に置換し、旧3頭身資産（Body/Face 001〜014、humanoid_v1、legacy 表情、関連テスト・ドキュメント）を撤去。

## 10. 未決事項

- ボディ（装備）は男女別に作るか。ローブなど体の線が出ない服は男女共通にするか（必要モデル数が約2倍変わる）。
- 獣人を蹠行脚のみにするか、趾行脚プロファイルを作るか。
- 身長範囲と、頭が小さくなることによる戦闘カメラでの視認性（身長を上げる / カメラ調整）。
- HPバー・選択マーカーの高さ、タイル上の見え方、武器のサイズ・握り位置の再調整。
- Tripo の出力が素体の比率にどこまで従うか（素体1体＋ボディ1体で検証）。
- 将来 Tripo API を使う場合: マルチビュー編集・自動リグ（関節位置を正規化の目印に使う）・メッシュ分割（頭/胴の自動切断）が候補。Studio と API は課金が別。
