# Character v2 量産 1: 一体型キャラを「頭」と「体」に分ける

> 対象: 通常頭身（Character v2 / `samples/JRPGCharacterEdit.tscn`）。ミニキャラ（`JRPGCharacterEdit2.tscn`、約3頭身）は対象外。
> 前提資料: [キャラクター制作・エディット設計 v1](../../character/character-creator-design-v1.md)（§3〜§6・§9）。この指示書はその Step 1 の続きで、「頭の差し替えテスト」で止まっている分離を、体まで含めて新しいキャラを足すたびに回せる手順にする。
> 種族ごとの頭身は別の指示書 [character-v2-race-head-ratio.md](character-v2-race-head-ratio.md) で扱う。

## 1. 目的

Tripo で作った一体型キャラ（`assets/characters/tripo/characters/<id>/model.glb`。頭と体が1メッシュ、Tポーズ、静的）を、

- `assets/characters/v2/head/<id>/`（首の切り口から上。顔・髪・兜・飾りを含む）
- `assets/characters/v2/body/<id>/`（首の切り口から下。服・鎧を含む体）

の2部品に分け、どちらも `standard` 骨格（`rigs/standard_v1.glb`）に乗せる。これで「AさんのからだにBさんの頭」を組み合わせられ、頭身（Head ボーンの拡大率）・体型シェイプキーもすべての部品で共通に使える。

新しいキャラを足すときにコードを書き換えなくて済むよう、キャラごとの値はコード内の辞書ではなく **設定ファイル1つ** に置く。

## 2. 現状（2026-12-25 の feature/admin で確認）

| 項目 | 現状 |
|---|---|
| 分割ツール | `tools/asset_gen/character_pipeline/build_v2_parts.py`（Blender）。頭は `HEADS` 辞書（test2 / test4 / noa_001 の3体）に切断高さ・顎の高さ・首の中心を直書き |
| 体 | 素体2体だけ（`body/base_standard_male_001`、`body/base_standard_female_001`）。一体型キャラの体を standard 骨格に乗せる処理はまだない |
| 女性素体の合わせ方 | `fit_female()` + `FEMALE`（首の持ち上げ、腕の前後、手の区間写像）。一体型キャラの体を合わせるときの手本になる |
| 首の規格 | `profiles/standard.json` の `neck_cut`（z 0.855、中心 (0, 0.023)、半径 0.035、32頂点の円）。体側の輪は Neck のみ、頭側は Neck→Head にブレンド |
| 頭の基準 | `head_reference`（顎 0.866〜頭頂 1.0、高さ 0.134）。頭は顎を中心にこの高さへ拡縮して置く |
| 実行時 | `scripts/character/v2/character_assembler_v2.gd` が `body/<id>` の Skeleton に `head/<id>` か `face/<id>` を載せる。`HeadScaleModifier` が頭身を決める |
| エディタの体の選択 | `character_edit_screen.gd` の `BASES` が `["001", "001", "standard"]` の1件だけ |
| 一体型キャラ固有の読み込み補正 | `build_rigged_character.py` の `CHARACTERS[<id>]`（`source_scale`、`clean`、`repose`）。test3 / test7 は原本が約95倍の大きさでノード2つ |
| 検証 | `verify_v2_parts.py`（Blender）、`capture_character_v2.gd`（Godot 撮影） |

## 3. 守ること

- `assets/characters/tripo/**/model.glb` は原本。絶対に上書きしない（AGENTS.md）。出力は `assets/characters/v2/` 以下だけ。
- 首の切り口は全部品で `neck_cut` の円・32頂点に合わせる。キャラごとに切り口の規格を変えない。
- 体には Head ボーンのウェイトを付けない。体の首の輪は Neck だけ。頭は輪が Neck、上へ行くほど Head（今の `head_weights` / `straighten_neck` をそのまま使う）。
- rest pose は `standard_v1` の1つだけ。キャラごとにボーン位置を手で入れない（メッシュ側を骨格に合わせる）。
- 体と頭の「組み合わせごと」の実行時補正は作らない。体の性質（高い襟など）は体の `normalization.json` の値として持つ。
- 既存の test2 / test4 / noa_001 の頭と素体2体の出力は、作業後もバイト単位で変わらないこと（回帰確認）。

## 4. 作業

### Step 1: キャラごとの値を設定ファイルに出す

`assets/characters/v2/sources/<id>.json` を新設し、`HEADS` 辞書の内容をここへ移す。`build_v2_parts.py` はこのフォルダを読み、`--only <id>` で1体だけ作れるようにする。

```json
{
  "id": "test2",
  "source": "assets/characters/tripo/characters/test2/model.glb",
  "source_sha256": "<原本のsha256>",
  "sex": "male",
  "profile": "standard",
  "label": "test2",
  "import": {"use_rigged_character_fix": true},
  "head": {"cut": 0.815, "chin": 0.825, "neck": [0.005, 0.018], "drop": []},
  "body": {
    "cut": 0.815,
    "neck": [0.005, 0.018],
    "landmarks": {"crotch": null, "shoulder_x": null, "wrist_x": null, "ankle_z": null},
    "arm_alignment": "whole_arm",
    "face_offset": [0, 0, 0],
    "drop": []
  }
}
```

- `import.use_rigged_character_fix`: true なら `build_rigged_character.CHARACTERS[<id>]` の `source_scale` / `clean` / `repose` を使って読み込む（`brc.import_source`）。新しいキャラで不要なら false にし、`import_base` で読む。
- `head` は今の `HEADS[<id>]` と同じ意味（`cut` = 原本で首が1本の輪になる高さ、`chin` = 原本の顎の高さ、`neck` = 首の輪の中心 x,y、`drop` = 捨てる浮遊片の箱）。
- `body` の `landmarks` は Step 2 の計測ツールが埋める（`null` のままならツールの計測値を使う）。
- `sex` はウェイトと体型シェイプキーの基準にする素体（`base_standard_male_001` / `base_standard_female_001`）を決める。
- `HEADS` 辞書と `--only` の choices はこのフォルダから作る。test2 / test4 / noa_001 は移した後に出力が変わらないことを確認する。

### Step 2: 計測ツール

`tools/asset_gen/character_pipeline/measure_whole_character.py`（Blender、読み取りのみ）を作る。

```powershell
& 'C:\Program Files\Blender Foundation\Blender 5.1\blender.exe' -b --factory-startup --python tools/asset_gen/character_pipeline/measure_whole_character.py -- --id test5
```

- 身長 1.0 に正規化した原本で次を測り、`sources/<id>.json` の下書き（無ければ新規、あれば `null` の所だけ埋める）を書く。
  - 首: 肩の上〜顎の下で、頭と胴の間の一番細い1本の輪（`boundary_loops` と同じ考え方）。`cut`、`neck`、半径。
  - 顎: 首の中心より前・正中付近（|x|<0.02）で切断高さより上の最下点（`build_base` と同じ求め方）。
  - 股下、肩の関節の |x|、手首の |x|、足首の高さ、腕の高さ（肩〜手首）。
  - 推定の頭身（身長 ÷（頭頂−顎））。参考値として出すだけで、どこにも使わない。
- 確認用の画像を `artifacts/character_v2/split/<id>/measure.png` に出す（正面・側面・背面、切断線と顎の線を描く）。
- 計測できないもの（首がフード・襟・ひげで隠れて輪が取れない等）は値を入れず、理由をログに出して止まる。その場合は人が値を決める（§5 の確認項目）。

### Step 3: 頭を作る

今の `build_head()` を Step 1 の設定で動かす。処理は変えない（切断 → 顎中心で `head_reference.height` に拡縮 → 首の輪を円へ → `head_weights` → `neck_thin` キー → `head/<id>/model.glb` と `normalization.json`）。

### Step 4: 体を作る（新規）

`build_body(<id>)` を作る。手本は `build_female()` / `fit_female()`。

1. 読み込み（Step 1 の `import`）。
2. 切断高さ `body.cut` より下を残す（`cut_part(..., 'below', ...)`）。`body.drop` の浮遊片を消す。
3. **骨格への合わせ込み**（メッシュを動かす。骨は動かさない）:
   - 縦: 股下と肩の高さを standard の値に合わせる区間写像（足首より下は動かさない。首まわりは `fit_female` の `neck_lift` と同じく、切断高さが `neck_cut.z` に来るよう持ち上げる）。
   - 横: 肩の関節・手首・指先の |x| を `STANDARD_HANDS` / 腕のボーン位置へ区間写像（`FEMALE['hand_x']` と同じやり方）。
   - 腕の向き: 原本の腕が前や下へ振れているときは肩を中心に1本の直線として水平に回す（旧パイプラインの `arm_alignment: "whole_arm"` と同じ考え方。`docs/character/tripo-character-pipeline.md`）。
   - 前後: 首元と足首の断面の中心を素体と同じ前後位置にそろえる（旧 `landmarks_v1`）。
4. 首の輪を `snap_neck(..., BASE_ADAPT)` で円へ。`body_weights` で輪を Neck のみにする。
5. スキン: `brc.skin(mesh, rig, STANDARD_SPEC)`（素体と同じ指定）。袖・裾の広い服でウェイトが裂ける場合は、旧パイプラインの `sleeve_weights` と同じ考え方で、腕の外側の頂点を腕のボーンだけから付け直す（必要になった体だけ、`sources/<id>.json` の `body.sleeve_weights` に書く）。
6. 体型シェイプキー `slim` / `bulky` / `muscle` と `neck_thin` を付ける（`body_shape_keys(..., sex)`、`neck_thin_key`）。シェイプキーで首の輪を動かさないこと。
7. クリップ `idle` / `walk` / `run` は素体と同じもの（`clips_001(sex)`）。
8. 出力: `body/<id>/model.glb`、`body/<id>/normalization.json`（`part: "body"`、`source`、`source_sha256`、`sex`、合わせ込みに使った値、`face_offset`）。
   - 高い襟・フードで顎が埋もれる体は `face_offset`（rest 空間、+Y 上・+Z 前、メートル）を持たせ、`character_assembler_v2.gd` がその体に載る全部の頭を平行移動する（旧パイプラインの Body の `face_offset` と同じ扱い）。

### Step 5: エディタに出す

- `assets/characters/v2/catalog.json` を作り、体と頭の一覧（id、表示名、性別、プロファイル）を持たせる。`build_v2_parts.py` が部品を書いたときに更新する。
- `character_edit_screen.gd` の `BASES` はこの一覧から作る（素体「001」は先頭のまま）。頭の一覧は今の `FACE_DIR` / `HEAD_DIR` の走査のままでよい。
- 保存済みレシピの互換: 体の id が一覧に無いときは素体に戻し、警告を出す。

### Step 6: 検証

- `verify_v2_parts.py` を、`body/` と `head/` のフォルダを走査して全部品を対象にするよう広げる（今の検査項目はそのまま: 共通 rest、体に Head ウェイトなし、輪が Neck のみ、全クリップ・頭の拡大率 0.8 / 1.0 / 1.25 / 1.62 で継ぎ目が離れない、シェイプキーで輪が動かない）。
- 追加の検査: 新しい体ごとに、合わせ込み前の原本の表面との距離（腕を除く胴・脚）を出し、大きくずれた所を報告する。
- `capture_character_v2.gd` に、新しい体×（自分の頭・素体の顔・別キャラの頭）× 頭身 5 / 6 / 7 の正面・側面・戦闘カメラの撮影を追加し、`artifacts/character_v2/split/<id>/` に出す。
- 目視で見ること: 首の継ぎ目のすき間・段差、襟と顎の重なり、歩行・走行で腕・袖・裾が裂けないか、手が腰の装備に埋もれないか。

## 5. 新しいキャラを足すときの手順（量産のくり返し）

1. Tripo Studio で作る（設計書 §8.1 の共通ルールと §8.4 のチェックリスト。特に「首が服・髪で隠れていない」）。
2. `assets/characters/tripo/characters/<id>/model.glb` に置く（原本）。
3. `measure_whole_character.py -- --id <id>` を実行し、`measure.png` で切断線と顎の線を確認する。
4. `sources/<id>.json` の `label`・`sex`・必要なら `drop` / `face_offset` を書く。
5. `build_v2_parts.py -- --only <id>` で頭と体を作る。
6. `verify_v2_parts.py` と `capture_character_v2.gd` を通し、画像を確認する。
7. Godot でインポートし、エディタで体・頭の選択肢に出ることを確かめてコミットする。

## 6. 進める順番

1. Step 1（設定の外出し）と回帰確認。
2. Step 2（計測ツール）。test2 / test4 / noa_001 の既存値と計測値を比べ、差が 3 mm 以内になることを確かめる。
3. Step 4 を test2 の体で作る（フード付きで首が短い難しい例。先に test4（素の首）で通してもよい）。
4. test / test5 / cecily_001 / test6 / test3 を順に追加する。
5. test7（ドワーフ）は脚が短く胴が長いので standard に合わせると体形が崩れる。種族の指示書で `dwarf` プロファイルを作るかどうかが決まるまで保留する。

## 7. 完了条件

- 対象キャラの `head/<id>` と `body/<id>` があり、どの体にどの頭を載せても、頭身 4.5〜7.5 の全範囲・idle / walk / run の全フレームで首の継ぎ目が離れない。
- 既存の頭3体と素体2体の出力が変わっていない。
- 新しいキャラを足す作業が §5 の手順だけで終わる（コードの辞書を書き換えない）。
- `docs/character/character-creator-design-v1.md` の §2 と §9 に結果を追記する。

## 8. やらないこと

- ミニキャラ（`mini_model.gd`）の鎧の頭の切り取り（今は鎧ごとに `_strip_head*` で実行時に切っている）。同じ考え方で事前に切る指示書は別に作る。
- Tripo API の利用、Tripo のパーツ分割機能での首の切断。
- 目の板を一体型キャラの頭に入れること（一体型の頭は描き込みの目のまま）。
