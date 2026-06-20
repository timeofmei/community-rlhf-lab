<mark class="conflict ours">
# 数据集：登录态用户档案与 Karma 抓取设计

配套文档：

- [[描述]]
- [[代码实现]]
- [[后处理与叙事]]
- [[发布形态]]
- [[风险与待决]]

记录关于「用户级活跃度 / karma」如何抓取、如何控量、如何拆模块的讨论结论。

## 背景：karma 是图片，不是数值

投票者模块（`pagerate/WhoRatedPageModule`）里，每个用户的活跃度彩条是挂在头像上的一个 CSS 背景图：

```html
<img class="small"
     src=".../avatar.php?userid=9477209&size=small..."
     alt="Alex_114"
     style="background-image:url(https://www.wikidot.com/userkarma.php?u=9477209)"/>
```

关键观察：**WhoRated 模块的 HTML 里没有任何活跃度数值**——没有 class、没有 data 属性、没有文本，等级只存在于 `userkarma.php` 那张 PNG 的像素里。想从这个模块读 karma，只能逐用户下载并解码图片，浪费带宽。所以不从这里取 karma。

## 更好的来源：UserInfoWinModule 返回文本 karma

点击投票者头像触发 `WIKIDOT.page.listeners.userInfo(<user_id>)`，向 `ajax-module-connector.php` POST 一个模块，返回的是用户信息弹窗 HTML，里面 karma 是**纯文本**，还附带其他用户档案字段。

已确认的请求（登录态）：

```
POST /ajax-module-connector.php
user_id=<id>&moduleName=users%2FUserInfoWinModule&callbackIndex=<n>&wikidot_token7=<token>
```

响应里的关键字段（示例用户 Ellov, user_id=8251012）：

| 字段 | DOM 位置 | 示例 | 用途 |
|---|---|---|---|
| 活跃等级（Karma） | `<td><b>活跃等级（Karma）</b></td>` 后一个 td 内 img 之前的文本 | `非常高` | 全 Wikidot 维度活跃度 |
| 账户类型 | `账户类型` 行 | `free` / `pro` | 用户层信号 |
| Wikidot.com 用户始于 | `odate` 的 `time_xxxx` 时间戳 | 2022-09-12 | 注册时长 / 资历 |
| 本站成员始于 | `odate` 的 `time_xxxx` 时间戳 | 2025-06-07 | 入站时长 |

这比单看 karma 彩条丰富得多，本质是一份迷你用户档案。

### karma 等级映射

Wikidot karma 是有序 6 档，均已在 karma 全量抽样中实测出现：

```
无 → 0    低 → 1    中等 → 2    高 → 3    非常高 → 4    上师 → 5
```

**最高档实测是「上师」，不是早期猜测的「大师」**（`fetch_users_auth.py` 映射保留「大师」别名以防站点措辞差异）。实现上**解析原始文本字符串**按表映射；未知标签保留原文、`karma_level=None`。日期取 `odate` 的 `time_xxxx` Unix 时间戳，比解析中文日期稳。

## 抓取量与封号风险

担心：站内用户很多，逐个抓 karma 会多出大量请求，怕被 ban。

结论：成本有上界、且一次性。

- karma 抓取**总请求数 = 全站去重后的独立用户数，且只抓一次**，不是「每票一次」也不是「每页一次」。
- 同一用户在多页投票，按 `user_id` 去重后只请求一次。
- 原始响应**落盘缓存**，再次遇到直接读文件、零请求。
- 估算：几千独立用户 × 每 2 秒一个 ≈ 1–2 小时，可分多次跑完，之后永久命中缓存。

真正决定会不会被 ban 的是**速率**而非累计量。缓解手段：

1. **慢 + 抖动**：延时 1.5–4s 随机，更像人。
2. **可中断可续跑**：缓存保证随时停、重启跳过已抓项，绝不重复请求。
3. **单独成一趟 pass**：不混进主爬虫，封了只影响这一层，数据集主体照样完整。
4. **可设上限** `--max-user-info N`：分多天慢慢攒。

## 模块拆分：沿 user_id 切分，不沿 URL

user-info 应单独成模块（建议 `fetch_users_auth.py`），但它的**输入是 `user_id` 集合，不是二级页面 URL 列表**。

依赖链：

```
二级页面(正文页) URL 列表
   → fetch_pages_auth   抓正文页 → page_id
   → fetch_votes_auth   WhoRated 模块 → votes.jsonl (page_id, user_id, vote)   ← user_id 在这一步采集完
   → fetch_users_auth   按 user_id 去重 → users.jsonl (karma, 注册时间, 账户类型)
```

`user_id` 在**投票采集那一步**就已全部拿到并写进 `votes.jsonl`。若让 user-info 模块吃 URL 列表，它得把每个正文页 + WhoRated 模块重抓一遍才能得到 user_id——等于把投票采集做两次，多请求又增加封号面。沿 `user_id` 切分能彻底解耦。

`fetch_users_auth.py` 契约：

- **输入**：`votes.jsonl` 的 `user_id` 列去重，或直接给 user_id 列表文件（`--user-ids-file`）。
- **输出**：`users.jsonl`。
- **缓存**：全局共享 `data/raw/auth/user_info/{user_id}.json`，跨页跨次去重。
- **节流**：1.5–4s 抖动、`--max-user-info N` 上限、可续跑。

## 实现完成状态（2026-06-19）

`fetch_users_auth.py` 已落地并跑完全量：

- 输入 `votes.jsonl` 按 `user_id` 去重；活跃号抓 `users/UserInfoWinModule`，注销号（`is_deleted`）不发请求、`karma=None`。
- 全局缓存 `data/raw/auth/user_info/{user_id}.json`，命中零请求；可续跑、`--max-user-info N` 上限、`--delay-min/--delay-max` 抖动。
- 输出 `users.jsonl` **6389 行**（活跃 6131 + 注销 258）。活跃 karma 覆盖 **100%**，未映射标签 0，失败 0。
- karma 等级分布：0无 3824 / 1低 700 / 2中等 809 / 3高 480 / 4非常高 255 / 5上师 63。账户类型 free 6121 / Pro 2 / 空 8。

实测纠正与修过的 bug：

1. **最高档是「上师」不是「大师」**；且部分用户 user-info 返英文 locale（none/low/medium/high/very high/guru）。中英标签均已入 `KARMA_LEVEL_BY_LABEL`，全量未映射标签为 0。
2. `resp.json()` 遇空/非 JSON 响应（瞬时限流/HTML 错误页）原会抛 `JSONDecodeError` 崩整个进程；已加 `except ValueError` 重试，耗尽则记 failed 继续。
3. 改映射后从缓存零请求重跑脚本即可重建正确 `users.jsonl`。

> 解析逻辑最初在 `main.py` 单页 probe 里验证（`summarize_user_info` / `fetch_user_info`），`fetch_users_auth.py` 已据此自包含实现，probe 不再使用。

## 决策小结

- 本会话决定**抓 karma**作为增强层（活跃号抓、注销号留 None），并已完成；离线自有投票活跃度仍作为零成本主信号并行保留。
- **不推断注销用户 karma**。讨论过"用活跃用户的 离线活跃度↔karma 共现关系外推注销号 karma"，结论是不做：karma 是全 Wikidot 全局指标而我们的活跃度只是本站局部足迹、注销号是有偏子样本、可用特征过少（无注册时间/无全局数据），外推大概率是加噪声。注销号 karma 一律 None，不标 inferred。
- karma / 注册时间 / 账户类型是**单独的、慢速可续跑**增强层，缓存保证永远只抓一次。
- 合规边界不变：只抓自己账号正常可见的公开档案，用户名对外哈希，原始登录态 HTML 不进公开发布包。
</mark><mark class="conflict theirs">
# 数据集：登录态用户档案与 Karma 抓取设计
</mark>

配套文档：

- [[描述]]
- [[代码实现]]
- [[后处理与叙事]]
- [[发布形态]]
- [[风险与待决]]

记录关于「用户级活跃度 / karma」如何抓取、如何控量、如何拆模块的讨论结论。

## 背景：karma 是图片，不是数值

投票者模块（`pagerate/WhoRatedPageModule`）里，每个用户的活跃度彩条是挂在头像上的一个 CSS 背景图：

```html
<img class="small"
     src=".../avatar.php?userid=9477209&size=small..."
     alt="Alex_114"
     style="background-image:url(https://www.wikidot.com/userkarma.php?u=9477209)"/>
```

关键观察：**WhoRated 模块的 HTML 里没有任何活跃度数值**——没有 class、没有 data 属性、没有文本，等级只存在于 `userkarma.php` 那张 PNG 的像素里。想从这个模块读 karma，只能逐用户下载并解码图片，浪费带宽。所以不从这里取 karma。

## 更好的来源：UserInfoWinModule 返回文本 karma

点击投票者头像触发 `WIKIDOT.page.listeners.userInfo(<user_id>)`，向 `ajax-module-connector.php` POST 一个模块，返回的是用户信息弹窗 HTML，里面 karma 是**纯文本**，还附带其他用户档案字段。

已确认的请求（登录态）：

```
POST /ajax-module-connector.php
user_id=<id>&moduleName=users%2FUserInfoWinModule&callbackIndex=<n>&wikidot_token7=<token>
```

响应里的关键字段（示例用户 Ellov, user_id=8251012）：

| 字段 | DOM 位置 | 示例 | 用途 |
|---|---|---|---|
| 活跃等级（Karma） | `<td><b>活跃等级（Karma）</b></td>` 后一个 td 内 img 之前的文本 | `非常高` | 全 Wikidot 维度活跃度 |
| 账户类型 | `账户类型` 行 | `free` / `pro` | 用户层信号 |
| Wikidot.com 用户始于 | `odate` 的 `time_xxxx` 时间戳 | 2022-09-12 | 注册时长 / 资历 |
| 本站成员始于 | `odate` 的 `time_xxxx` 时间戳 | 2025-06-07 | 入站时长 |

这比单看 karma 彩条丰富得多，本质是一份迷你用户档案。

### karma 等级映射

Wikidot karma 是有序 6 档。目前只直接观测到 `非常高`：

```
无 → 0    低 → 1    中等 → 2    高 → 3    非常高 → 4    大师 → 5
```

`非常高=4` 已确认，其余中文标签未逐一观测。实现上**解析原始文本字符串**按表映射；未知标签保留原文、`karma_level=None`，等真实跑出来后再把缺的档位补进映射表，不靠记忆硬写。日期取 `odate` 的 `time_xxxx` Unix 时间戳，比解析中文日期稳。

## 抓取量与封号风险

担心：站内用户很多，逐个抓 karma 会多出大量请求，怕被 ban。

结论：成本有上界、且一次性。

- karma 抓取**总请求数 = 全站去重后的独立用户数，且只抓一次**，不是「每票一次」也不是「每页一次」。
- 同一用户在多页投票，按 `user_id` 去重后只请求一次。
- 原始响应**落盘缓存**，再次遇到直接读文件、零请求。
- 估算：几千独立用户 × 每 2 秒一个 ≈ 1–2 小时，可分多次跑完，之后永久命中缓存。

真正决定会不会被 ban 的是**速率**而非累计量。缓解手段：

1. **慢 + 抖动**：延时 1.5–4s 随机，更像人。
2. **可中断可续跑**：缓存保证随时停、重启跳过已抓项，绝不重复请求。
3. **单独成一趟 pass**：不混进主爬虫，封了只影响这一层，数据集主体照样完整。
4. **可设上限** `--max-user-info N`：分多天慢慢攒。

## 模块拆分：沿 user_id 切分，不沿 URL

user-info 应单独成模块（建议 `fetch_users_auth.py`），但它的**输入是 `user_id` 集合，不是二级页面 URL 列表**。

依赖链：

```
二级页面(正文页) URL 列表
   → fetch_pages_auth   抓正文页 → page_id
   → fetch_votes_auth   WhoRated 模块 → votes.jsonl (page_id, user_id, vote)   ← user_id 在这一步采集完
   → fetch_users_auth   按 user_id 去重 → users.jsonl (karma, 注册时间, 账户类型)
```

`user_id` 在**投票采集那一步**就已全部拿到并写进 `votes.jsonl`。若让 user-info 模块吃 URL 列表，它得把每个正文页 + WhoRated 模块重抓一遍才能得到 user_id——等于把投票采集做两次，多请求又增加封号面。沿 `user_id` 切分能彻底解耦。

`fetch_users_auth.py` 契约：

- **输入**：`votes.jsonl` 的 `user_id` 列去重，或直接给 user_id 列表文件（`--user-ids-file`）。
- **输出**：`users.jsonl`。
- **缓存**：全局共享 `data/raw/auth/user_info/{user_id}.json`，跨页跨次去重。
- **节流**：1.5–4s 抖动、`--max-user-info N` 上限、可续跑。

## 当前实现状态

`main.py`（仍是单页 probe）里已实现 C 路径的解析与抓取：

- `summarize_user_info(body, user_id)`：解析 name / karma 等级 / 账户类型 / 注册时间 / 入站时间。
- `fetch_user_info(...)`：POST `users/UserInfoWinModule`，按 `user_id` 落盘缓存，命中即跳过。
- `collect_user_infos(...)`：遍历投票者按 `user_id` 去重，仅对真实网络请求限速。
- `--fetch-user-info` 开关：默认关闭，开启才在 WhoRated 之后抓档案。

待办（拆真正模块时）：

1. 缓存目录从单页 probe 目录改为**全局共享路径**（`data/raw/auth/user_info/`），否则跨页去重失效。
2. 延时改 1.5–4s **随机抖动**。
3. 加 `--max-user-info N` 上限。
4. 把这块从 probe 抽成 `fetch_users_auth.py`，输入改为 `votes.jsonl` / user_id 列表。

## 决策小结

- v1 数据集**默认不抓 karma**；优先用聚合自有投票/作者数据算活跃度（零额外请求、零封号风险）。
- karma / 注册时间 / 账户类型作为**可选的、单独的、慢速可续跑**增强层，缓存保证永远只抓一次。
- 合规边界不变：只抓自己账号正常可见的公开档案，用户名对外哈希，原始登录态 HTML 不进公开发布包。
