# キャラクターの保存とマップ配置

通常頭身は「samples/JRPGCharacterEdit.tscn」の左パネル下部、ミニキャラは「samples/JRPGCharacterEdit2.tscn」の「保存・読み込み」を開きます。

1. 保存先を選び、名前を入力して「名前を付けて保存」を押します。同名なら上書き確認が出ます。
2. 保存先のキャラが縦に一覧で並びます。クリックするとそのキャラに切り替わり、再編集できます。編集中の内容は保存されないので、残したいときは先に保存してください。名前を変えて保存すると元のキャラを残して別キャラを作れます。
3. 旧通常頭身レシピがある場合は「旧レシピを読み込む」から開き、名前を付けて保存してください。
4. 不要なキャラは一覧でクリックして選び、「選択したキャラを削除」を押します。確認後、JSON は OS のごみ箱に移動します（元の場所に戻せば復元できます）。個人用と制作用の両方に保存したキャラは、それぞれで削除してください。制作用はマップの SavedCharacter が参照していないことを確かめてから削除してください。

| 用途 | 保存先 | SavedCharacter のインスペクター |
| --- | --- | --- |
| NPC・制作用 | `res://data/characters/<種類>/<名前>.json` | Recipe Path に JSON を指定し、Local Name は空にする |
| プレイヤー・個人用 | `user://character_edit/characters/<種類>/<名前>.json` | Local Name に保存名、Local Kind に種類を指定する |

種類は通常頭身が `standard`、ミニキャラが `mini` です。ゲーム制作用の書き込みは Godot エディター版で実行した場合に利用できます。JSON はプロジェクトにコミットし、配布時にはエクスポート設定で動的に読む JSON（`*.json`）とキャラクター用のモデル・テクスチャも含めてください。

## 3D マップへの配置

`res://scenes/characters/SavedCharacter.tscn` をマップの子としてインスタンス化し、上表の項目と位置・向きを設定します。実行時に組み立てるため、エディターのビューポート上では空の Node3D です。同じ JSON を複数のマップで参照できます。変更は次の生成時に反映されます。

JRPG フィールドに置くときは `Field Look` をオンにすると、フィールドの大きさ（1.5 倍）と陰影になります。

## JRPGWorldSample2 での操作

`samples/JRPGWorldSample2.tscn` は、保存したキャラクターだけを操作キャラにします（`include_saved_characters`）。保存データがひとつもなければ通常頭身の素体で始まります。敵はゴブリン 1 体です。

- B / V / 左スティック押込：保存したキャラクターを切り替える。個人用と制作用に同じ内容で保存したキャラは 1 人にまとめる
- 装備パネル：武器の変更、納刀、ミニキャラの構えと体の向き（左半身・正面・右半身。全武器共通で、キャラを切り替えると保存時の向きに戻る。保存データは変わらない）、エディット画面と同じ攻撃ボタン。J・K・L と G（防御）も使える
- 座る：C（あぐら）/ X（長座）。座ったまま C か X を押すと次の座り方、移動キーで立つ。ミニキャラは表情パネル下の「座る」で10種類から選べ、武器は座っている間しまい、立つと戻る。通常頭身は武器なしか納刀中だけ座れる（C：両膝立て、X：片足を伸ばす）
- 武器なしと納刀中は攻撃できない
- 開始地点のそばに、保存したキャラクター全員が横一列に並ぶ（`SavedLineup` ノード、`scripts/character_edit/saved_lineup.gd`）。位置・間隔（`Spacing`）・向く先（`Face Toward`）はインスペクターで変えられる。当たり判定はない
- 保存データはマップの開始時に読むため、エディット後はマップを起動し直す

## エディット画面と共通の動き

エディット画面とフィールドは同じコードで動くので、次を変えると両方に反映されます。

| 変えるもの | 場所 |
| --- | --- |
| 攻撃の一覧と名前 | `scripts/character_edit/character_motion.gd`（`ATTACKS`、ミニ専用は `MINI_ATTACKS`） |
| 通常頭身の戦闘モーション・エフェクト・命中時刻 | `scripts/world_jrpg/sword_combat.gd` |
| ミニキャラの戦闘モーション | `scripts/character_edit/mini_combat.gd`、両手剣の攻撃・防御とエフェクトは `mini_greatsword.gd`、片手剣（盾あり・なし）の攻撃・防御とエフェクトは `mini_sword.gd`、短剣（二刀）の四段突き・回転斬り・防御とエフェクトは `mini_daggers.gd`、刀の「標準」・攻撃・防御とエフェクトは `mini_katana.gd`、槍は `mini_spear.gd`（モデルは `mini_spear_prop.gd`、ジャンプの光と衝撃波は `mini_spear_fx.gd`）、格闘は `mini_fists.gd`。槍・格闘・斧はミニキャラ専用（`appearance.gd` の `MINI_WEAPONS`） |
| 槍の３段突き・６段突きの速さと狙い、ジャンプ | `mini_spear.gd` の `TRIPLE_HITS`・`SEXTUPLE_HITS`（突きごとの時刻と高さ）、`JUMP_KEYS`。姿が消える時間は `GONE`、着地は `LANDS`、前に出る距離は `AHEAD` |
| 格闘の２段パンチ・コンボ・６連撃の速さ | `mini_fists.gd` の `PUNCH_HITS`・`COMBO_HITS`・`RUSH_HITS`（打撃ごとの時刻） |
| ミニキャラの武器の見た目（「武器・攻撃プレビュー」の「武器の見た目」：標準・王国。武器種とは別に選べ、キャラと一緒に保存。刀は標準だけ、斧は王国だけなので欄を隠す） | 一覧と対応する武器は `scripts/character_edit/mini_arsenal.gd`。モデルは `tools/asset_gen/character_pipeline/split_weapon_sheet.py` が `assets/characters/tripo/weapon/kingdom/model-1〜3.glb`（1つに3種類。変更しない）から1つずつ切り出し、同じフォルダーに書き出す（大きさと握る位置は `WEAPONS`。変えたら `mini_arsenal.gd` の `TIPS`・`STAFF_FOOT`・`SHIELD_FOOT` も、槍は `mini_spear_prop.gd` の `TIP`・`FOOT` も合わせる。弓の弦は動く弦と重なるので除く）。確認：`godot --headless --path . --script res://test/mini_weapon_look_test.gd`。構えや攻撃のチェック `check_mini_stances.gd`・`sword`・`daggers`・`staff`・`facings` は、末尾に `-- kingdom` を付けると王国の見た目で調べる |
| 格闘の小手（「武器の見た目」が王国のとき。しぐさ・騎乗中は外し、納刀中は腰に下げる） | 腕への合わせ方は `split_weapon_sheet.py` の `CUFF`・`WRIST_AT`・`HAND`・`MIDDLE`、腕と一緒に動かす処理と、中に入る手と袖口を隠す範囲は `mini.gdshader` の `gauntlets`・`in_gauntlet` |
| ミニキャラの斧（ID は `greataxe`。構え・攻撃・防御は両手剣と共通。「前構え」だけ斧独自） | `scripts/character_edit/mini_axe.gd`（斧だけの違い：刃の向き、エフェクトの半径、刃を上にして柄の先で地面に立てる構えと「スキル発動３」）。斧独自の攻撃を足すときは、このファイルの `clips()`・`impacts()`・`slashes()` に加え、`mini_combat.gd` の `CLIPS` と `character_motion.gd` の `MINI_ATTACKS` の `greataxe` に登録する。構えは `mini_weapon_stances.gd` の `greataxe*` |
| 槍・格闘の「スキル発動」（ダメージなし） | １・２は片手剣と共通の動き。槍の３は `mini_spear.gd` の `PLANT_KEYS` |
| 攻撃によるスタン（片手剣+盾の「シールドバッシュ」） | 秒数は `mini_sword.gd` の `FX` の `stun`、敵の状態は `scripts/character/enemy_character.gd` の `stun`、頭上の星は `scripts/world_jrpg/stun_fx.gd` |
| 片手剣・短剣・杖・刀・弓の「スキル発動１」「スキル発動２」（ダメージなし。短剣・杖・刀は片手剣と同じ動き、弓は左右反転） | 動きは `mini_sword.gd` の `ROAR_KEYS`・`RAISE_KEYS`（弓の反転と傾きは `mini_bow.gd`）、発動の瞬間は `CASTS`、光のエフェクトは `mini_cast_fx.gd`（いずれも `scripts/character_edit/`） |
| 両手剣の「スキル発動１」〜「スキル発動３」（ダメージなし） | １・２の動きは片手剣と共通。３の動きは `scripts/character_edit/mini_greatsword.gd` の `PLANT_KEYS`、回す速さと回数は `WHIRL_TIME`・`WHIRL_TURNS`、発動の瞬間は `CASTS`。終わった後は歩く・攻撃する・構えを選び直すまで「地面に立てる」の構えのまま（`SETTLES`、保存した構えは変わらない） |
| ミニキャラの立ちポーズ（エディット画面の「しぐさ」のみ） | `scripts/character_edit/mini_stand_poses.gd` |
| ミニキャラの座りポーズ（エディット画面の「しぐさ」とフィールドの「座る」。あぐら・正座・しゃがみ・横座り・片膝立て・長座・ぺたん座り・絶望・座禅・跪坐） | `scripts/character_edit/mini_sit_poses.gd`。確認：`godot --headless --path . --script scripts/character_edit/check_mini_sit_poses.gd` |
| ミニキャラの武器ごとの待機の構え（「武器・攻撃プレビュー」の「待機の構え」。キャラと一緒に保存） | `scripts/character_edit/mini_weapon_stances.gd`（両手剣・片手剣・短剣・杖・槍・格闘の「標準」は `STANDARD`、両手剣・斧の「脇構え」は `WAKI_*`、斧の「前構え」は `greataxe_spear`。「前構え」と槍の「標準」「下段の構え」の左半身・右半身は専用の体勢で `*_ASIDE`、左は右の左右反転） |
| ミニキャラの構えの向き（「武器・攻撃プレビュー」の「体の向き」：左半身・正面・右半身。どの構えとも組み合わせられ、キャラと一緒に保存） | `scripts/character_edit/mini_weapon_stances.gd` の `FACINGS`（角度は `TURN`）。「左半身」の体勢（下半身は「右半身」の左右反転で右足が前、上半身は武器を正面に向ける）は `LEFT`・`LEFT_BOW`（槍と格闘は `mirrors`：全身が左右反転）、目線を正面に戻す量は `mini_combat.gd` の `FACING_GAZE`。歩行・攻撃・納刀中は正面を向く |
| ミニキャラの納刀（武器の位置と、納刀中の待機・歩行の腕） | `scripts/character_edit/mini_combat.gd`。腰の武器は片手剣 `HIP_SWORD_*`、短剣 `HIP_DAGGER_*`（左右の腰に1本ずつ）、格闘の小手 `HIP_GAUNTLET_*`（左右の腰に1つずつ。見た目が標準の素手は腕を下ろすだけ）、武器をよける腕の開きは `ARM_PAST_WEAPON`、刀の柄に添える左手は `REST_ON_HILT`。背中の両手剣の高さは `BACK_SWORD_RISE`。背負う武器（`BACK_WORN`：両手剣・杖・弓・槍）は武器なしと同じ待機・歩行 |
| ミニキャラの表情 | `scripts/character_edit/mini_expressions.gd`、口の絵は `mini_expression_mouths.svg`、描画は `mini.gdshader` の `ex_*` |
| ミニキャラの目の形（9番目の「ツリ目三白眼」以降の8種類） | 輪郭は `tools/bake_mini_drawn_eyes.py`（実行すると `mini_drawn_eyes.png` を書き出す）、瞳の位置・大きさは `mini.gdshader` の `DRAWN_IRIS`、瞳の絵は不気味目と共通の `eerie_iris` |
| ミニキャラのしわと目の傷（「顔」の「しわ」「目の傷」。右目・左目はキャラから見た向き。キャラと一緒に保存） | `scripts/character_edit/mini.gdshader` の `face_wrinkles`・`eye_scar` |
| ミニキャラの目と眉毛の位置（「顔」の「目の間隔」「目の高さ」「眉毛の間隔」「眉毛の高さ」。100% が元の位置。キャラと一緒に保存） | `scripts/character_edit/mini.gdshader` の `eye_shift`・`brow_shift`、スライダーの範囲は `mini_editor.gd`。確認：`godot --headless --path . --script res://test/mini_face_position_test.gd` |
| 「研究者のローブ」のフードと内側の服の色（「衣装」の「フード」「ローブの内側」。このローブを選んだときだけ表示し、共通の「布」は隠す。キャラと一緒に保存） | 塗り分けの範囲は `scripts/character_edit/mini.gdshader` の `scholar_cloth`、服装ごとの色欄の表示は `mini_editor.gd` の `outfit_rows`。確認：`godot --headless --path . --script res://test/mini_robe_color_test.gd` |
| ミニキャラのエルフの耳（「顔」の「耳の種類」「耳の長さ」。キャラと一緒に保存） | `scripts/character_edit/mini_ears.gd`（素体の耳を先端へ伸ばす。向きと長さは `REACH`、反りは `LIFT`、細さは `TAPER`、スライダーの範囲は `LENGTHS`）。確認：`godot --headless --path . --script res://test/mini_ears_test.gd` |
| ミニキャラの頭装備（「衣装」の「頭装備」「頭装備の色」「房・縁の色」。服装とは別に選べ、キャラと一緒に保存。着けている間は髪とエルフの耳を隠し、兜は顔と立体髭も隠す） | 一覧は `scripts/character_edit/mini_model.gd` の `HEADGEAR`（顔が出るものは `HOODS` にも書く）、色は `mini.gdshader` の `headgear_tint`。モデルは `tools/asset_gen/character_pipeline/extract_mini_headgear.py` が `assets/characters/tripo/armor-head/<番号>/model.glb`（体と一体。変更しない）から頭装備だけを切り出し、同じフォルダーの `head.glb` に書き出す（大きさと位置は `HEADS` の `fit`、首の切り口は `neck`、フードの首布の範囲は `CLOTH`）。襟やケープのある服装・マントでフードの首布が埋まるときは、`mini_model.gd` の `COLLAR_ROOM`／`CLOAK_ROOM` で外へ逃がす。確認：`godot --headless --path . --script res://test/mini_headgear_test.gd` |
| 通常頭身の走り | `scripts/character_edit/preview_run.gd` |

待機の構えの確認：`godot --headless --path . --script scripts/character_edit/check_mini_stances.gd`

槍と格闘の確認：`godot --headless --path . --script scripts/character_edit/check_mini_spear_fists.gd`

構えの向きの確認：`godot --headless --path . --script scripts/character_edit/check_mini_facings.gd`（末尾に `-- left` などを付けるとその向きだけ）

確認：`godot --headless --fixed-fps 60 --path . --script res://test/saved_world_test.gd -- mini`（`standard` も同様）

## ミニキャラの表情

エディット画面の「表情」で「通常」と30種類の表情を試せます。「顔をアップ」で拡大、「順番に再生」で自動的に切り替わります。目の色・まぶたと眉の種類・肌の色などキャラの設定は保ったまま、眉・まぶた・瞳・口と、涙・汗・赤面などの記号を重ねます。しぐさ・歩行・攻撃と同時に使えます（しぐさ自身の表情より優先）。

- 表情は保存データに含めません。同じキャラを場面ごとに違う表情で使えます。
- マップでは SavedCharacter の `Expression` に ID を入れるか、`npc.set_expression("anger")` で切り替えます。`""` で元の顔に戻ります。ID は `mini_expressions.gd` の `LIST` のキーです。
- `LIST` に項目を足すと、エディット画面のボタンも増えます。
- 「糸目」「キツネ目」のキャラは、目を開ける表情でも細目のままです。

### 話す

フィールドの「表情」と「座る」の間の「話す」（なし・普通・叫ぶ）で、口だけを動かします。目や眉などは選んだ表情のままで、座り・歩行・攻撃とも同時に使え、「なし」で表情の口に戻ります。

- マップでは SavedCharacter の `Talk` に ID（`normal`・`shout`）を入れるか、`npc.set_talk("normal")` で始め、`npc.set_talk("")` で止めます。保存データには含めません。
- 口の順番と長さは `scripts/character_edit/mini_talk.gd` の `LIST`、口の絵は `mini_expression_mouths.svg` の `talk_*`・`shout_*` です。`LIST` に項目を足すとボタンも増えます。

確認：`godot --headless --path . --script res://test/mini_expression_test.gd`

## スクリプトからの生成

```gdscript
extends Node3D

const Actor := preload("res://scripts/character_edit/saved_character.gd")
const Store := preload("res://scripts/character_edit/character_store.gd")

func _ready() -> void:
	var names := Store.list_names("mini", true)
	for i in names.size():
		var path := Store.path_for("mini", names[i], true)
		var npc := Actor.spawn(self, path, Vector3(i * 2.0, 0, 0))
		npc.play_animation("idle")
```

第2引数（list_names）と第3引数（path_for）の true はゲーム制作用です。省略すると個人用になります。位置は親ノードのローカル座標です。両タイプで idle、walk、run を使用できます。攻撃は操作キャラ（ExplorerActor の `attack`、`skill`、`play_attack`）から再生します。歩行アニメーションによる座標移動はありません。

保存対象は外見・装備・納刀状態です。移動制御、当たり判定、会話、戦闘能力などはマップやゲーム側で設定します。配置ごとの状態を保存する場合は、キャラクター定義を示す character_id とは別に配置ごとの ID を使用してください。
