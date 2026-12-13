# キャラクターエディットの衣装制作

対象は samples/JRPGCharacterEdit.tscn の standard 001。元の GLB は変更しない。ゲーム本編のキャラクターに着せる場合は preview_character.gd のメッシュ準備と dress の呼び出しも移植する。

## 追加手順

1. scripts/character_edit/character_edit_screen.gd の WARDROBE に保存用の固定 ID と表示名を登録する。outfit は服、gear は鎧、dye は服の色、cape はマント、cape_color はマントの色。空文字は未着用。既存の ID は変更しない。色違いだけなら dye に #rrggbb と名前を加えればよい。
2. 新しい形状は preview_character.gd の dress で ID を判定して渡す。衛士の鎧と旅団の戦装束は costume_parts.gd、白銀騎士の鎧とマントは order_costume.gd に分けている。セーブには表示順や型番号を使わない。
3. 密着する布やブーツは wardrobe.gdshaderinc に描く。neck_join.gd の CUSTOM2.x は首の接合用に予約済み。yzw は補正前の座標で、身長 1、Y が上、Z が正面。体型やポーズが変わっても柄の位置を保てる。
4. 硬い装飾は costume_parts.gd の _rings で骨に取り付ける。断面を高さ、左右半径、前後半径、次の断面までの色の順で並べる。男女共通の設計から性別と体格による補正だけを分ける。長い裾や関節をまたぐ服には専用のスキン付きメッシュと素体と同名の体型キーを用意する。腰布は腰の骨に固定し、hem.gdshader が左右の太ももの角度に応じて裾を持ち上げる。

## 確認

プロジェクト直下で Godot --headless -s scripts/character_edit/check_wardrobe.gd を実行。新しい型はテストの ID 一覧と取付数にも追加する。男女、着脱、JSON 復元、モーション切替の確認後、正面、側面、背面で細身と太め、走行時の肩、裾、首の貫通を目視確認する。

[男性の表示例](male.png) / [女性の表示例](female.png)

## 素体とモーションの確認

[男性の正面・横・手・走行](male-motion.png) / [女性の正面・横・手・走行](female-motion.png)

- preview_character.gd の NECK_DROP は身長を 1 とした首の補正量。頭身計算と首の移動に同じ値を適用する。_sculpt の補正は標準 001 の T ポーズ座標を使う。
- preview_hands.gd は手首から先の三角形を除外し、左右の Hand ボーンに手を取り付ける。DIGITS は人差し指から小指までの付け根、長さ、半径、開き、曲がり。走行時は Curl で指を曲げる。
- preview_run.gd は標準 001 と同じ階層、ボーン名、脚の長さを前提にエディター専用の run を生成する。LEG の 16 ポーズが一周期、反対脚は半周期遅れ。別の骨格を採用する場合は脚の長さと接地計算を合わせる。
## 武器と攻撃のプレビュー

[武器タブ](weapon-panel.png) / [男性の8技](male-actions.png) / [女性の8技](female-actions.png)

武器タブで種類を選ぶと技名のボタンが有効になる。上から剣、両手剣、双剣、杖の順。各行は左から構え、技1の2場面、技2の2場面。攻撃中に他の武器や通常動作に切り替えると再生を中止する。保存対象は wardrobe.weapon の固定 ID だけで、武器欄のない既存データは未装備として開く。

- fantasy_prop.gd はプレビュー用の簡易モデルと発光色を管理する。外観を置き換える場合は原点とローカル Y 方向を維持する。
- attack_clips.gd は専用の AnimationLibrary「showcase」に8つのクリップを登録する。標準001のスケルトンを前提とする。各技の長さ、ポーズとタイミングを CLIPS で管理し、同じ時刻のデータを preview_arsenal.gd が両腕の姿勢とエフェクトに反映する。
- 新種を追加したら画面側の WARDROBE、ATTACK_NAMES、PROP_FRAME に同じ ID を登録し、check_wardrobe.gd のテスト対象を増やす。技の再生は画面の play_attack(0) または play_attack(1) を使う。戦闘判定は含まない。

## 白銀騎士の鎧と騎士のマント

[装備欄](order-panel.png) / [男性](male-order.png) / [女性](female-order.png)

- 鎧は gear の order、マントは cape の mantle。マントはインナー、戦装束、衛士の鎧とも併用できる。白銀騎士の鎧を着ている間は下の服を隠す。鎧を外すと元の服と色が戻る。
- cape_color は #rrggbb を保存する。自由色も着脱や性別切替時に維持する。古いレシピはマントなし、色は紺青として復元する。
- knight_mesh.gd は standard 001 の身長の千分の一を単位に、骨ごとに断面や前面のパネルをまとめる。モデルの体型が変わったときに作り直す。マントの染色ではメッシュを維持し、knight_finish.gdshader の dye だけを変更する。
- マントは胸と腰のボーンの変換を補間して支え、脚の振りと移動状態から裾のなびきを計算する。前垂れは高く上がった脚に合わせて前に出る。布の衝突シミュレーションは行わない。