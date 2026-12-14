# アーリス地方 — JRPGWorldSample4

## 起動

Godot エディターで `samples/JRPGWorldSample4.tscn` を開いて F6。
コマンドライン例（プロジェクトルート）:

```sh
godot --path . res://samples/JRPGWorldSample4.tscn -- --spawn=1180,1740
godot --path . res://samples/JRPGWorldSample4.tscn -- --view=arlis
godot --path . res://samples/JRPGWorldSample4.tscn -- --view=arlis_falls
godot --path . res://samples/JRPGWorldSample4.tscn -- --view=arlis_cave
godot --path . res://samples/JRPGWorldSample4.tscn -- --view=arlis_volcano
godot --path . res://samples/JRPGWorldSample4.tscn -- --view=arlis_ruins
```

既存の開始地点、キャラクター、アステリア城下町、戦闘、天候システムは変更しない。
追加の探索領域は arlis_field_world.gd に隔離され、Sample4 のみが使用する。

## 地図（X, Z / m）

| 地点 | 座標 |
|---|---|
| アーリス南門 | 1180,1728 |
| 中央広場 | 1180,1650 |
| 北門 | 1180,1572 |
| 湖畔への道 | 1180,1510 |
| 滝の正面 | 830,1630 |
| 滝の裏の大洞窟 | 735,1630 |
| 洞窟出口 | 690,1525 |
| 黒焔火山 | 615,1600 |
| 古代文明の街 | 630,1480 |

湖は既存の星見の湖を活用し、新規のアーリス川が流入する。洞窟は既存の単一高さフィールドに沿った地表切削＋別メッシュの天井と山体キャップ。山体キャップ上は独立した歩行階層ではない。火山は洞窟の先の屋外に置き、古代都市へつながる。

## 受け入れ確認（未実行）

- Godot のインポート、GDScript とシェーダーのコンパイル、シーン起動がエラーなしで完了すること。
- 南門から中央広場、北門、湖畔まで歩けること。四門、街路、市場、建物・城壁の障害判定を確認。
- 西門から滝へ移動し、浅瀬を通って洞窟に進入できること。洞窟内と曲がり角でカメラが天井や山体を貫通しないか、出口まで歩けるか確認。
- 川から湖への接続、滝の上端と水面、洞窟の天井と山肌、溶岩流と地形の隙間・ちらつきを確認。
- 火山の溶岩上に進入できないこと、火山東側と古代都市の探索経路が確保されていること。
- 昼夜、雨、遠距離カメラ、戦闘グリッド、既存地点で回帰がないこと。
- 目標実機で初期ロード時間、ストリーミングの停止時間、FPS、VRAM、ドローコールを計測すること。
- 既存の Tripo アセットの商用利用権を確認し、見た目の品質とライティングを実機レビューすること。

現時点はコードによる環境構築と静的確認段階。完成品質、動作、性能、ライセンスは未認証。
