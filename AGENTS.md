# AGENTS.md

## 核心原则

这是一个面向简历和面试的 LLM 后训练 / RLHF 项目。主线是把真实中文创作社区的 up/downvote、用户活跃度和讨论信号转换为奖励信号与偏好对，再做小规模、可复现的 SFT / RM / DPO 实验。

第一目标不是堆功能，而是让用户真正学会并能被面试官追问。做任何实现时，都要同时考虑：

- 这一步的输入、输出和核心假设是什么。
- 这一步能学到什么后训练知识。
- 如果结果不好，可能的失败模式是什么。
- 面试官追问时应该如何解释。

详细实验路线、学习点和面试材料要求见 `note/实验指导.md`。

## 数据与笔记

默认数据集：

- `timeofmei/backrooms-wikidot-cn`

不要重新爬取网站，除非用户明确要求。数据集背景、字段假设、采集说明、风险和叙事以 `note/` 目录中的本地笔记为准。

优先阅读：

- `note/项目描述.md`
- `note/数据集/`
- `note/实验指导.md`

## 路径约定

- 大型数据、模型、训练输出放入 `outputs/`，不要提交大型原始数据或 checkpoint。
- 可阅读、可复盘、可用于面试准备的报告放入 `note/实验报告/`。
- 配置文件应显式、可复现。
- 公共产物中的用户名应匿名化或哈希化。

推荐产物：

- `note/实验报告/dataset_profile.md`
- `note/实验报告/learning_log.md`
- `note/实验报告/experiment_log.md`
- `note/实验报告/interview_qa.md`
- `note/实验报告/evaluation_report.md`

## 开发环境

本项目使用 `uv` 管理 Python 环境和依赖。优先使用 `uv` 命令，不要手动维护 `requirements.txt`，也不要直接用全局 `python` / `pip` 安装项目依赖。

常用命令：

```bash
uv sync
uv add <package>
uv add --dev <package>
uv run python <script.py>
uv run pytest
```

如需运行项目脚本，优先使用：

```bash
uv run python -m <module>
```

Git commit 信息使用中文，并写得具体一些。至少说明本次改动的目的和范围；如果有验证，也写明验证方式。优先使用类似格式：

```text
完善实验报告路径与笔记同步约定

- 将报告产物统一放到 note/实验报告
- 增加 WSL 到 Windows Obsidian 的手动同步脚本
- 验证 sync_notes_to_windows.sh --dry-run 可正常列出同步内容
```

## 笔记同步

`note/` 的文件本体在 WSL 项目目录下。Windows Obsidian 侧是镜像目录，不再建立指向 WSL 的链接。

当修改了 `note/` 下的笔记后，手动同步到 Windows Obsidian：

```bash
scripts/sync_notes_to_windows.sh --dry-run
scripts/sync_notes_to_windows.sh
```

同步方向：

```text
WSL:     /home/flame/code/project/community-rlhf-lab/note/
Windows: /mnt/c/Users/Emily/Documents/Obsidian/Intern/项目/后训练RL/
```

脚本使用 `rsync --delete`，Windows 侧会被镜像成与 WSL `note/` 一致。

## 推荐实现顺序

1. 数据加载与画像：检查字段、split、投票、文本、tag、时间戳，输出 `note/实验报告/dataset_profile.md`。
2. 奖励信号构造：实现 `net_score`、`vote_count`、`upvote_ratio`、`controversy`，如有用户级数据再做 activity/karma 加权。
3. 偏好对构造：生成 RM / DPO 可用的 chosen/rejected pairs，控制 tag、长度、投票数和页面类型。
4. 轻量 baseline：先做启发式、长度、tag/category、小模型排序或回归 baseline。
5. RM / DPO 实验：优先小型中文模型和低成本 smoke run，PPO / GRPO 只作为扩展目标。
6. 评估与复盘：同时评估 ranking 和 generation，必须包含失败案例和偏置分析。

## 面试红线

不要写自己解释不了的内容，尤其避免：

- 没有指标或 case study 就写“显著提升”。
- 只做普通微调却声称完整 RLHF。
- 说“真实用户偏好”但不讨论投票噪声、用户偏置和曝光偏差。
- 说“奖励模型学会社区审美”但没有 baseline 和失败分析。
- 写“大模型训练经验”但讲不清数据格式、loss、显存和训练参数。

最终简历表达应聚焦：

> 真实社区反馈驱动的 reward modeling / preference learning / DPO 后训练流程。

避免把项目描述成：

- “训练 Backrooms 故事生成器”
- “爬 wiki 微调模型”
- “预测文章分数”

## 硬件与约束

- 主要硬件：本地 RTX 5060 Ti 16GB 和 AMD 9600X。
- 可以使用云 GPU，但项目不应依赖多卡训练。
- 优先做小型、可复现实验，不追求大模型规模叙事。
- 尊重数据集 license 和 attribution 要求。
