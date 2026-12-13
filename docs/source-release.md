# 源码包托管说明（Release）

## 为什么不放进仓库普通目录

| 限制 | 数值 |
|---|---|
| GitHub 仓库普通文件上限 | 100MB / 个 |
| Release 附件上限 | 2GB / 个 |
| 四套源码合计 | 5.4G（解压后 7.7G+）|

冰雪那套 `bxcq.zip` 3.2G，包里单个可执行文件就有 105MB，普通目录直接拒收；四套解压后约 35 万个文件，也不适合当仓库内容。
所以走 Release：**一个文件上限 2GB，公开仓库匿名可下，不需要任何账号**。

## 要传的文件

打 tag `src-v1`，传这 5 个（冰雪 3.2G 超过 2GB，按 1.8G 切成两卷）：

| 附件名 | 大小 | 对应 |
|---|---|---|
| `fyqst.zip` | 326M | 绯雨骑士团 |
| `jz.zip` | 888M | 九州八荒录 |
| `angel.zip` | 951M | 大天使之剑（原名叫「大天使之剑.zip」，改成 ASCII 避免 URL 编码）|
| `bxcq.zip.part-aa` | 1.8G | 复古冰雪 第 1 卷 |
| `bxcq.zip.part-ab` | 1.4G | 复古冰雪 第 2 卷 |

校验值在 `scripts/source-sha256.txt`，`fetch-source.sh` 下完自动比对，不一致直接失败。

## 上传步骤

1. 打开 https://github.com/yanghui205/chuanqi-h5-docker/releases/new
2. Tag 选 `src-v1`（没有就新建），标题随便写「源码包」
3. 把上面 5 个文件拖进附件区，等进度条走完
4. Publish release

传完用下面命令验证链接通不通（应返回 302/200，不是 404）：

```bash
for f in fyqst.zip jz.zip angel.zip bxcq.zip.part-aa bxcq.zip.part-ab; do
  printf '%-20s %s\n' "$f" \
    "$(curl -sIL -o /dev/null -w '%{http_code}' \
       https://github.com/yanghui205/chuanqi-h5-docker/releases/download/src-v1/$f)"
done
```

## 怎么生成这些文件

在有源码的机器上：

```bash
mkdir -p release-src && cd release-src
cp /path/03_绯雨骑士团/fyqst.zip .
cp /path/02_九州八荒录/jz.zip .
cp /path/06_大天使之剑/大天使之剑.zip angel.zip
split -b 1800M -a 2 /path/01_复古冰雪传奇H5/bxcq.zip bxcq.zip.part-
sha256sum fyqst.zip jz.zip angel.zip | tee SHA256SUMS
cat bxcq.zip.part-* | sha256sum | awk '{print $1"  bxcq.zip"}' | tee -a SHA256SUMS
```

把 `SHA256SUMS` 里四个值写进 `scripts/source-sha256.txt`（格式：`套装名  sha256  文件名`）。

## 换版本

传新 tag（如 `src-v2`）后，用 `REL_BASE` 覆盖默认地址即可，不用改脚本：

```bash
REL_BASE=https://github.com/yanghui205/chuanqi-h5-docker/releases/download/src-v2 ./deploy.sh fyqst
```