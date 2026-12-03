# 发布手册：GitHub + Zenodo（代码部分）

> 配套 `README.md` / `LICENSE` / `NOTICE.md` / `CITATION.cff` 都在本目录。
> 数据在 ScienceDB（记录 `10.57760/sciencedb.01cuc`，待审核），代码单独发这里。

---

## 0. 目标与边界

**目标**：代码有一个公开仓库 + 一个可引用的 DOI，满足审稿意见 R2-M3（"deposit the reconstruction code … and cite it"）。

**边界**：

- 仓库里**只放代码与文档**，不放数据、不放结果 `.mat`（已在 `.gitignore` 里挡掉）。
- 顺序是：先 GitHub 公开（审稿人今天就能点开）→ 再 Zenodo 归档拿 DOI（正式引用）。
- Zenodo 归档会冻结那一刻的仓库快照，所以**文档改完再归档**。

---

## 1. 本地仓库（3 条命令）

```bash
cd "/Users/dengyimin/Desktop/work/ultrafast/ptychography/imaging_article/ole/review/code_release"
git init -b main
git add . && git status --short      # 确认只有 11 个 .m + 5 个文档，没有 .mat / results
git commit -m "Reconstruction and analysis code for OLEN-D-26-03252 (v1.0.0)"
```

`git status` 里若出现 `data/`、`results/`、`*.mat`，先停下检查 `.gitignore`（当前已覆盖）。

## 2. GitHub 建仓（网页操作，约 2 分钟）

1. 登录 GitHub → 右上 `+` → **New repository**
2. 名称建议 `olen-dual-channel-ptychography`；**Public**；**不要**勾选 "Add a README"（本地已有）
3. 建完后按页面给的地址推送：

```bash
git remote add origin https://github.com/lenao311/olen-dual-channel-ptychography.git
git push -u origin main
```

4. 打开仓库页面确认：文件列表里 16 个文件、README 正常渲染、LICENSE 显示 MIT。
   把仓库 URL 记下来，第 5 节和论文里都要用。

## 3. 打一个版本标签

```bash
git tag -a v1.0.0 -m "Code release v1.0.0 (OLEN-D-26-03252)"
git push origin v1.0.0
```

## 4. Zenodo 归档（二选一，推荐 A）

**A. GitHub 集成（不用 token，以后每次发 release 自动归档）**

1. `https://zenodo.org` → 登录 → 右上头像 → **Settings** → **GitHub**
2. 找到 `lenao311/olen-dual-channel-ptychography` → 把开关拨到 **On**
3. ⚠️ **Zenodo 只归档开关打开之后发布的 release**。仓库里现成的 `v1.0.0`（2026-12-03 已建）是开关打开之前发的，**不会被归档**；拨好开关后发一个新版本触发：
   ```bash
   cd ole/review/code_release
   git commit --allow-empty -m "chore: trigger v1.0.1 Zenodo archive"
   git tag -a v1.0.1 -m "v1.0.1"
   git push origin main --tags
   gh release create v1.0.1 --title "v1.0.1" --notes "Same content as v1.0.0; first release archived to Zenodo."
   ```
4. 等 1–2 分钟，Zenodo 的 `Settings → GitHub` 页面会出现该仓库的 **DOI 徽章**，点进去就是归档记录

> 徽章给的是 **concept DOI**（指向全部版本）——正文引用它；版本 DOI 只指向某一快照。
> 集成只归档**仓库归档时**的内容；`.gitignore` 里的东西不会进去（数据不会混进来，这是对的）。

**B. 手动上传（不想授权 GitHub 时）**

1. `zenodo.org` → 右上 `New upload`
2. 把本目录打成一个 zip 拖进去（**先确认 zip 里没有 `data/`、`results/`、`*.mat`**）
3. Upload type 选 **Software**；Title 抄 `CITATION.cff` 的 title；作者顺序与论文一致（邓意民、曹伟）
4. License 选 **MIT**；Version `1.0.0`
5. `Save draft` → 自己核对作者与许可证 → 再点 **Publish**
6. 记下 DOI（形如 `10.5281/zenodo.xxxxxxx`）

**这一步是唯一不可逆的动作**：发布后 DOI 永久生效、记录不能删，只能发新版本。核对三件事再点 Publish：
作者顺序、许可证（MIT）、标题里写的是不是这篇论文。

## 5. 回填 DOI（两处）

归档拿到 DOI 后，改两处并再发一个 `v1.0.1`（Zenodo 会给新版本 DOI，**旧 DOI 永久指向 v1.0.0**，所以论文里引用 **concept DOI**，即 "Cite all versions" 那串）：

1. `README.md` 第 8 节 "Citation" 里的 "DOI to be added once the release is published" → 换成 concept DOI
2. `CITATION.cff` 里加一行 `doi: 10.5281/zenodo.xxxxxxx`（放在 `version` 下面）

```bash
git add README.md CITATION.cff && git commit -m "Add archived release DOI"
git tag -a v1.0.1 -m "Docs: add release DOI" && git push && git push origin v1.0.1
```

## 6. 论文里怎么写（三处，别漏）

**① 正文新增 Data and Code Availability 段**（放在 Conclusion 之前或致谢之后）：

```latex
\section*{Data and code availability}
The raw diffraction data supporting this study are openly available in the
Science Data Bank at \url{https://doi.org/10.57760/sciencedb.01cuc}
(CSTR: 31253.11.sciencedb.01cuc). The reconstruction and analysis code is
available at \url{https://github.com/lenao311/olen-dual-channel-ptychography}
and archived at \url{https://doi.org/10.5281/zenodo.xxxxxxx}.
```

> **注意**：ScienceDB 记录的 DOI 目前是**预留未注册**状态（`doi.org` 仍 404）。审核通过、DOI 可解析之前，正文里先把 DOI 换成该记录的**私有链接**或改成 "in press, DOI to be activated on publication"，别留一个点了 404 的链接。审核通过后回来把 DOI 换上去即可。

**② 回复信**（`response_to_reviewers.tex` 第 43 行、153–155 行的 `\todo{}`）：

> Both the raw diffraction data (38.9 GB, six measurement sets) and the complete
> reconstruction/analysis code are now publicly available; see the new "Data and
> code availability" section of the revised manuscript.

**③ Revision cover letter**（`revision_cover_letter.tex:23`）：同上加一句，指向同一段。

## 7. 发布前检查清单（逐条打勾）

- [ ] `git status` 干净，仓库里没有 `.mat` / `data/` / `results/`
- [ ] 仓库是 **Public**，匿名浏览器能打开
- [ ] README 里的 ScienceDB 链接与 DOI 正确（`10.57760/sciencedb.**01cuc**`，不是 `0t1cuc`）
- [ ] `LICENSE` 是 MIT；`NOTICE.md` 写明 `sunwrap.m` 的归属与 Maier 2015 引用
- [ ] `CITATION.cff` 作者顺序、ORCID 与论文一致
- [ ] Zenodo 记录的 License 也是 MIT、Upload type 是 Software
- [ ] 论文里三处（正文段、回复信、cover letter）都指向同一个 concept DOI
- [ ] 归档后把 DOI 回填 README 与 CITATION.cff

## 8. 常见坑

| 现象 | 原因 / 处理 |
|---|---|
| Zenodo 归档里出现 `data/` | `.gitignore` 没生效或文件已被 `git add -f`；先 `git rm --cached` 再归档 |
| 论文里 DOI 打不开 | 用了 version DOI 或 ScienceDB 的预留 DOI 尚未注册；论文引 concept DOI，数据引注册后的 DOI |
| 审稿人说"代码跑不起来" | 检查 README 第 3 节四步是否真的照抄可跑；`run_dataset(...,'DryRun',true)` 应秒回 |
| 仓库体积异常大 | `git count-objects -vH` 看 `size-pack`；几百 KB 才是正常的（纯文本代码） |
| 想改代码后再归档 | 发新 tag + 新 release，Zenodo 自动出新版本；concept DOI 不变 |
