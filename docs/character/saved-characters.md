# キャラクターの保存とマップ配置

通常頭身は「samples/JRPGCharacterEdit.tscn」の左パネル下部、ミニキャラは「samples/JRPGCharacterEdit2.tscn」の「保存・読み込み」を開きます。

1. 保存先を選び、名前を入力して「名前を付けて保存」を押します。同名なら上書き確認が出ます。
2. 同じ保存先の一覧から選び、「選択したキャラを読み込む」を押して再編集します。名前を変えて保存すると元のキャラを残して別キャラを作れます。
3. 旧通常頭身レシピがある場合は「旧レシピを読み込む」から開き、名前を付けて保存してください。

| 用途 | 保存先 | SavedCharacter のインスペクター |
| --- | --- | --- |
| NPC・制作用 | `res://data/characters/<種類>/<名前>.json` | Recipe Path に JSON を指定し、Local Name は空にする |
| プレイヤー・個人用 | `user://character_edit/characters/<種類>/<名前>.json` | Local Name に保存名、Local Kind に種類を指定する |

種類は通常頭身が `standard`、ミニキャラが `mini` です。ゲーム制作用の書き込みは Godot エディター版で実行した場合に利用できます。JSON はプロジェクトにコミットし、配布時にはエクスポート設定で動的に読む JSON（`*.json`）とキャラクター用のモデル・テクスチャも含めてください。

## 3D マップへの配置

`res://scenes/characters/SavedCharacter.tscn` をマップの子としてインスタンス化し、上表の項目と位置・向きを設定します。実行時に組み立てるため、エディターのビューポート上では空の Node3D です。同じ JSON を複数のマップで参照できます。変更は次の生成時に反映されます。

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

第2引数（list_names）と第3引数（path_for）の true はゲーム制作用です。省略すると個人用になります。位置は親ノードのローカル座標です。両タイプで idle、walk、run を使用できます。歩行アニメーションによる座標移動はありません。

保存対象は外見・装備・納刀状態です。移動制御、当たり判定、会話、戦闘能力などはマップやゲーム側で設定します。配置ごとの状態を保存する場合は、キャラクター定義を示す character_id とは別に配置ごとの ID を使用してください。
