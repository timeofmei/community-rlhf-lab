# Community RLHF Lab

基于真实中文社区反馈的 LLM 后训练 / RLHF 实验项目。

本项目面向大模型后训练、Reward Model、Preference Learning、DPO / RLHF 相关实习准备。核心目标不是训练一个故事生成器，而是把真实社区中的 up/downvote、用户活跃度和讨论信号转换为可分析、可训练、可面试复盘的奖励信号和偏好数据。

## 项目目标

项目希望回答几个问题：

- 如何把有噪声的社区 up/downvote 转换为可用 reward signal？
- 用户活跃度或 karma 加权是否能提高偏好信号质量？
- Reward Model 是否优于简单启发式 baseline？
- DPO 或小规模 RL 是否能改善模型的排序和生成行为？
- 后训练过程中会出现哪些失败模式，例如长度偏置、流行 tag 偏置、模板化写作和 reward hacking？

推荐项目叙事：

> 基于真实中文社区反馈构建后训练流水线，将用户投票、活跃度和讨论信号转换为奖励建模与 DPO 数据，比较 base / SFT / RM / DPO 行为变化，并分析长度偏置、流行度偏置和 reward hacking 等失败模式。

## 数据来源

默认使用 Hugging Face 上已处理的数据集：

- `timeofmei/backrooms-wikidot-cn`

不要默认重新爬取网站。数据集背景、字段假设、采集说明和风险记录在 `note/` 中，尤其是：

- `note/项目描述.md`
- `note/数据集/`
- `note/实验指导.md`

## 技术路线

当前规划按小型、可复现的研究工程路线推进：

1. 数据加载与画像：检查 split、字段、文本、投票、tag、时间戳等信息。
2. 奖励信号构造：构造 `net_score`、`vote_count`、`upvote_ratio`、`controversy`，并在可能时加入用户活跃度加权。
3. 偏好对构造：生成 RM / DPO 可用的 chosen/rejected pairs，并控制 tag、长度、投票数和页面类型。
4. 轻量 baseline：先做启发式、长度、tag/category、小模型排序或回归 baseline。
5. RM / DPO 实验：优先使用小型中文模型做低成本 smoke run。
6. 评估与复盘：同时评估 ranking 和 generation，记录失败案例和偏置分析。

详细实验指导见 `note/实验指导.md`。

## 目录结构

```text
.
├── AGENTS.md                         # 后续 agent 的简短工作约定
├── CLAUDE.md                         # Claude Code 入口说明
├── README.md
├── pyproject.toml
├── uv.lock
├── scripts/
│   └── sync_notes_to_windows.sh       # 将 WSL note/ 同步到 Windows Obsidian
├── note/
│   ├── 项目描述.md
│   ├── 实验指导.md
│   ├── 数据集/
│   └── 实验报告/
└── outputs/                           # 大型生成产物、模型输出、训练结果，默认不提交
```

## 环境准备

项目使用 `uv` 管理 Python 环境和依赖。

```bash
uv sync
```

运行脚本时优先使用：

```bash
uv run python -m <module>
```

添加依赖：

```bash
uv add <package>
uv add --dev <package>
```

## 笔记同步

`note/` 的文件本体放在 WSL 项目目录下。Windows Obsidian 侧只作为镜像目录使用。

修改 `note/` 后，手动同步到 Windows Obsidian：

```bash
scripts/sync_notes_to_windows.sh --dry-run
scripts/sync_notes_to_windows.sh
```

同步脚本使用 `rsync --delete`，Windows 侧会被镜像成与 WSL `note/` 一致。

## 当前状态

项目处于初始化阶段。已有内容主要包括：

- 项目说明与 agent 工作约定
- 数据集背景笔记
- 实验指导文档
- `uv` 项目配置
- WSL 到 Windows Obsidian 的笔记同步脚本

后续优先实现数据加载、数据画像和奖励信号构造。

## 面试导向

这个项目的产出不仅是代码，还包括可被面试追问的实验记录：

- `note/实验报告/dataset_profile.md`
- `note/实验报告/learning_log.md`
- `note/实验报告/experiment_log.md`
- `note/实验报告/interview_qa.md`
- `note/实验报告/evaluation_report.md`

简历表达应聚焦“真实社区反馈驱动的 reward modeling / preference learning / DPO 后训练流程”，避免把项目描述成单纯的故事生成器、爬虫项目或分数预测项目。
