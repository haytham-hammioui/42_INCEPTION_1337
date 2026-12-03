# 📚 Inception — Documentation hub

[← Repository README](../README.md) · [🐳 Implementation](../inception/) · [🏗️ Architecture diagram](../assets/architecture.svg)

Welcome to the documentation for **42 / 1337 Inception**. Start with the learning roadmap, follow the day-by-day notes, and use the defense guide to test the completed infrastructure.

## Start here

| Resource | Purpose |
|---|---|
| [🗺️ Learning roadmap](Roadmap.md) | Day-by-day path from Linux processes to Docker, networking, volumes, security, and deploying the complete stack |
| [📘 My learning notes](learn/) | Explanations and exercises written while following the roadmap |
| [🧪 Defense guide](DEFENSE_GUIDE.md) | Hands-on verification, FTPS transfer, WordPress/MariaDB tests, and port-change examples |
| [🛠️ Implementation README](../inception/README.md) | How the runnable Docker infrastructure works |
| [👤 User guide](../inception/USER_DOC.md) | How to run and use the services |
| [⚙️ Developer guide](../inception/DEV_DOC.md) | Setup, Compose configuration, secrets, volumes, and debugging |

## Repository layout

```text
42_INCEPTION_1337/
├── README.md
├── assets/
│   ├── architecture.svg
│   └── architecture.png
├── docs/
│   ├── README.md                ← you are here
│   ├── Roadmap.md
│   ├── learn/
│   └── DEFENSE_GUIDE.md
└── inception/
    ├── Makefile
    ├── README.md
    ├── USER_DOC.md
    ├── DEV_DOC.md
    └── srcs/
        ├── docker-compose.yml
        └── requirements/
```

**Path tip:** Links in this file are relative to **`docs/`**. For example, `Roadmap.md` means `docs/Roadmap.md`, whereas `../inception/` moves up to the repository root and then into the runnable project.

**Run Docker commands from `inception/`, not from `docs/` or the repository root.** Secrets and the local `.env` file are excluded from Git and must be created locally.
