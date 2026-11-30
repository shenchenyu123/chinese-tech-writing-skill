# chinese-tech-writing 技能安装说明

中文技术文档写作技能。安装后有两件事生效：

- 技能进入 DSH：可以用 `/chinese-tech-writing` 调用，也会在相关任务里自动匹配。
- 全局规则写进 `AGENTS.md`：之后写中文文档默认遵守，不用每次提醒。

## 系统要求

- macOS 10.15 Catalina 或更高；Linux 同样可用
- 已安装 DeepSeek Harness
- 系统自带的 Bash 与 Perl 即可，不需要额外安装运行时

## 三步安装

1. 解压 zip。确认 `install.sh`、`agents-snippet.md` 和 `chinese-tech-writing` 文件夹在同一层。
2. 在终端进入解压目录，运行：

```bash
chmod +x install.sh
./install.sh
```

3. 看到“安装完成”后，新开一个 DSH 会话，输入：`你现在默认遵守哪些写作规范？`
   能答出 `chinese-tech-writing` 和 `AGENTS.md` 的路径，就算装好了。

## 安装做了什么

| 动作 | 位置 |
| --- | --- |
| 复制技能 | `~/.dsh/skills/chinese-tech-writing/` |
| 写入规则 | `~/.dsh/AGENTS.md`，用 `<!-- chinese-tech-writing:begin -->` 和 `<!-- chinese-tech-writing:end -->` 包住 |

设置了环境变量 `DSH_HOME` 时，会优先使用 `$DSH_HOME`，不再用 `~/.dsh`。

规则段是追加的，不会动 `AGENTS.md` 里已有的内容；重复安装只会替换这一段，不会重复追加。

## 参数

| 参数 | 作用 |
| --- | --- |
| `--force` | 技能目录已存在时覆盖安装 |
| `--no-default` | 只装技能，不写 `AGENTS.md` |
| `--uninstall` | 删除技能，并从 `AGENTS.md` 移除规则段 |
| `--dsh-home <路径>` | 安装到指定的 DSH 目录，用于测试或多套环境 |

## 卸载

```bash
./install.sh --uninstall
```

只删本技能加入的内容；`AGENTS.md` 如果还有其他内容会保留，删空了才删除文件。

## 手动安装

不想跑脚本时：

1. 把 `chinese-tech-writing` 整个文件夹复制到 `~/.dsh/skills/`。
   正确层级是 `skills/chinese-tech-writing/SKILL.md`，不要多套一层。
2. 把 `agents-snippet.md` 的内容追加到 `~/.dsh/AGENTS.md`，没有这个文件就新建。

## Windows

Windows 上用 PowerShell 脚本，参数名换成 `-Force`、`-NoDefault`、`-Uninstall`、`-DshHome`：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1
```

Windows 默认执行策略禁止运行脚本，`-ExecutionPolicy Bypass` 不能省。安装位置是 `%USERPROFILE%\.dsh\skills\chinese-tech-writing\` 与 `%USERPROFILE%\.dsh\AGENTS.md`；检查脚本用 `check-style.ps1`。

## 常见问题

**提示“Permission denied”**
脚本没有执行权限。运行 `chmod +x install.sh` 再执行。

**提示“Operation not permitted”**
技能目录在受保护的位置。确认 `DSH_HOME` 指向你自己的目录，而不是 `/usr/local` 之类的系统路径。

**新会话里没有这个技能**
检查目录层级，`skills` 只扫描一层；再确认文件名是 `SKILL.md`，不是 `skill.md`。改完新开会话。

**`AGENTS.md` 里本来就有内容**
脚本会保留原内容，只在后面追加规则段。手动安装时注意不要覆盖原文件。

**提示“技能目录已存在”**
说明之前装过。加 `--force` 覆盖；如果你改过里面的文件，先备份。

**想只对某个项目生效**
把技能放到 `<项目根>/.dsh/skills/chinese-tech-writing/`，规则写进 `<项目根>/AGENTS.md`，再删掉用户级的那一份。

**检查脚本报 “Can't open perl script”**
路径写错了，或把目录当成了文件。脚本接受目录，会递归查找 `.md`、`.markdown`、`.txt`；路径里有空格时用引号包起来。

**检查脚本运行报编码错误**
脚本只认 UTF-8。用 `file -I 文档.md` 确认编码，GBK 文件先转成 UTF-8。
