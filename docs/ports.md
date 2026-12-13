# 端口规划

四套都跑 `--network host`，所以端口不能重叠。下面这套分配已经错开，直接照用即可。

| 项目 | 网页 | 数据库 | 客户端网关 |
|---|---|---|---|
| 绯雨骑士团 | 8888 | 3306 | 9901 / 20001 / 9001-9005 |
| 大天使之剑 | 81 | 3307 | 9007 |
| 复古冰雪传奇 | 8080 | 3308 | 1001 / 1002 |
| 九州八荒录 | 88（后台 89） | 3309 | 8010 |

## 为什么要错开数据库端口

每套源码都自带一个 MySQL/MariaDB，以前是「一台机器一套服务」的写法，全默认 3306。
现在四套挤在一台机器上，host 网络下 3306 只能有一个，所以各自分配 3307/3308/3309。

入口脚本会自动把这个端口同步到三处，不用手工改：

1. 服务端配置文件里的 `Port = 3306`（大天使 `DBServer.txt` / `GameWorld.txt`，冰雪 `*.txt`）
2. PHP 的 `mysqli.default_port`（写进 `/etc/php/8.1/fpm/conf.d/98-dbport.ini`），兼容层的 `mysql_connect` 默认读它
3. 站点里 PDO 的 DSN（`mysql:host=127.0.0.1;dbname=...` 补上 `;port=xxxx`）

## 想换端口

改 `scripts/lib.sh` 里的 `app_web_port` / `app_db_port`，或者直接给容器传环境变量：

```bash
docker run -d --name fyqst --network host \
  -e GAME_IP=192.168.1.43 -e WEB_PORT=8888 -e DBPORT=3306 \
  -v ~/game-data/fyqst-mysql:/var/lib/mysql fyqst-h5:1.0
```

大天使、冰雪、九州都支持 `DBPORT`；绯雨默认就是 3306，不需要传。
