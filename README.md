# Pyxis

日本のテレビ放送を録画して観るサーバーを、Linux 1 台で立てるための構成です。
番組表からの予約、ライブと録画の視聴、エンコード、CM・OP・ED のスキップをブラウザで使えます。

中身は次の 3 つで、Pyxis は動作を確かめた版の組み合わせを固定して配っています。

- [Puppis](https://github.com/NewWorldOrg/Puppis): チューナーを動かし、録画を書く
- [Carina](https://github.com/NewWorldOrg/Carina): 番組表・予約・録画・配信の API
- [Vela](https://github.com/NewWorldOrg/Vela): 画面

## 要るもの

- amd64 の Linux と、Docker 25 以上(Compose v2)
- チューナー。Linux DVB で見えるカード、CECH-ZD1、PIX-DT295 のどれか
- B-CAS カードとカードリーダー。ホストで pcscd を動かしておく
- 録画用のディスク。地上波は 1 時間で約 7 GB

Intel か NVIDIA の GPU があれば、エンコードとライブの変換に使います。
NVIDIA には、NVIDIA Container Toolkit とドライバー 530.41.03 以上が要ります。

## 立てる

```bash
git clone https://github.com/NewWorldOrg/Pyxis.git
cd Pyxis
cp .env.example .env
cp driver/examples/driver-dvb.json driver/driver.json
```

`.env` にデータベースのパスワードとデータの置き場所を書き、そのディレクトリを作っておきます。
重ねて使うファイルは `.env` の `COMPOSE_FILE` に並べます。
`driver/driver.json` はチューナーに合わせます。
どちらもファイルの中に説明があります。

```bash
docker compose up -d
docker compose logs app | grep 'Sign in as'
```

ブラウザで `http://<サーバーのアドレス>/` を開き、ログに出たユーザー名とパスワードでログインします。
設定画面でパスワードを変え、チャンネルをスキャンすれば使えます。

USB のチューナーは `examples/tuner-usb.yml` と `driver/examples/driver-usb.json` を使います。
GPU は `examples/gpu-intel.yml` か `examples/gpu-nvidia.yml` を `COMPOSE_FILE` に足します。
`.env` に無い Carina の設定は、`compose.override.yml` の `app` の `environment` に書きます(一覧は Carina の README)。

## 録画用のディスクを足す

ディスクをまとめて置くディレクトリを 1 つ決め、そのすぐ下に 1 台ずつマウントします。
再起動のあともマウントされるように `/etc/fstab` にも書きます。

```bash
sudo mkdir -p /srv/disks/hdd1
sudo mount /dev/sdb1 /srv/disks/hdd1
```

`.env` の `COMPOSE_FILE` に `examples/disks.yml` を足し、`CARINA_DISKS_DIR=/srv/disks` と書いて、録画していないときに起動し直します。

```bash
docker compose up -d
```

画面の「設定 > 保存先」にディスクが出るので、「録画に使う」を入れます。
新しい録画をどのディスクに録るかと、録画の移動も同じ画面で行います。
2 台目からは、マウントすれば画面に出ます。

使えるのは、この機械につないだディスクです。
ネットワーク越しのディスクと、FUSE でマウントしたディスク(NTFS-3G など)には対応していません。

## 更新

録画中とライブの視聴中は避けます。
先にデータベースと鍵を控えておきます。

```bash
docker compose exec db pg_dump -U carina -Fc carina > carina-$(date +%Y%m%d).dump
tar -C "$(grep ^CARINA_KEYS_DIR= .env | cut -d= -f2)" -cf keys-$(date +%Y%m%d).tar .
```

```bash
git fetch --tags
git checkout v0.22.0
docker compose pull
docker compose stop app
docker compose up -d
```

0.22.0 までのように `-f` で `examples/` のファイルを重ねていたときは、先に `.env` の `COMPOSE_FILE` に書いておきます(例は `.env.example`)。
書かずに更新すると、チューナーや GPU がコンテナに渡りません。

## 困ったとき

ログは画面の「設定 > ログ」で読めます。
画面が開かないときは、コンテナのログを見ます。

```bash
docker compose logs --since 1h app driver
```

## Kubernetes

```bash
helm install carina oci://ghcr.io/newworldorg/charts/pyxis --version 0.22.0 -n tv --create-namespace -f values.yaml
```

値は `charts/pyxis/values.yaml` にあります。
録画用のディスクを足すときは、ディスクをまとめてマウントしたノードのディレクトリを `persistence.disks.hostPath` に書きます。
driver は特権で動くので、名前空間の Pod Security は `privileged` にします。

## 版の組み合わせ

| Pyxis | Carina | Puppis | Vela | PostgreSQL | Caddy |
| --- | --- | --- | --- | --- | --- |
| 0.22.0 | v2.13.0 | v0.10.1 | v1.15.0 | 18.6(Debian) | 2.11.7 |
| 0.21.0 | v2.12.0 | v0.10.1 | v1.14.0 | 18.6(Debian) | 2.11.7 |
| 0.20.0 | v2.11.0 | v0.10.1 | v1.14.0 | 18.6(Debian) | 2.11.7 |
| 0.19.0 | v2.10.0 | v0.10.1 | v1.14.0 | 18.6(Debian) | 2.11.7 |
| 0.18.0 | v2.9.0 | v0.10.1 | v1.13.0 | 18.6(Debian) | 2.11.7 |
| 0.17.0 | v2.8.0 | v0.10.1 | v1.13.0 | 18.6(Debian) | 2.11.7 |
| 0.16.0 | v2.7.0 | v0.10.1 | v1.12.0 | 18.6(Debian) | 2.11.7 |
| 0.15.0 | v2.7.0 | v0.10.1 | v1.11.0 | 18.6(Debian) | 2.11.7 |
| 0.14.0 | v2.7.0 | v0.10.1 | v1.10.0 | 18.6(Debian) | 2.11.7 |
| 0.13.1 | v2.6.1 | v0.10.1 | v1.9.1 | 18.6(Debian) | 2.11.7 |
| 0.13.0 | v2.6.0 | v0.10.0 | v1.9.0 | 18.6(Debian) | 2.11.7 |
| 0.12.0 | v2.5.0 | v0.7.0 | v1.8.0 | 18.6(Debian) | 2.11.7 |
| 0.11.0 | v2.4.0 | v0.6.2 | v1.7.0 | 18.6(Debian) | 2.11.7 |
| 0.10.1 | v2.3.0 | v0.6.2 | v1.6.0 | 18.6(Debian) | 2.11.7 |
| 0.10.0 | v2.3.0 | v0.6.1 | v1.6.0 | 18.6(Debian) | 2.11.7 |
| 0.9.0 | v2.2.0 | v0.6.0 | v1.5.0 | 18.6(Debian) | 2.11.7 |
| 0.8.0 | v2.1.1 | v0.5.0 | v1.4.1 | 18.6(Debian) | 2.11.7 |
| 0.7.0 | v2.1.0 | v0.4.0 | v1.4.0 | 18.6(Debian) | 2.11.7 |
| 0.6.0 | v2.1.0 | v0.3.0 | v1.4.0 | 18.6(Debian) | 2.11.7 |
| 0.5.0 | v2.0.0 | v0.2.0 | v1.3.0 | 18.6(Debian) | 2.11.7 |
| 0.4.0 | v2.0.0 | v0.1.1 | v1.2.0 | 18.6(Debian) | 2.11.7 |
| 0.3.0 | v2.0.0 | v0.1.1 | v1.1.0 | 18.6(Debian) | 2.11.7 |
| 0.2.0 | v2.0.0 | v0.1.1 | v1.1.0 | 18.6(Alpine) | 2.11.7 |
| 0.1.0 | v2.0.0 | v0.1.1 | v1.0.0 | 18.6(Alpine) | 2.11.7 |

## ライセンス

AGPL-3.0-only です。
各イメージに同梱したソフトウェアのライセンスは、イメージ内の `/usr/share/doc/` にあります。
