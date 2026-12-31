import ast, glob, importlib.util, os, re, shutil, subprocess, sys, zipfile

NAMES = {"telebot": "pyTelegramBotAPI", "telegram": "python-telegram-bot", "aiogram": "aiogram",
         "pyrogram": "pyrogram", "telethon": "telethon", "telepot": "telepot", "tgcrypto": "tgcrypto",
         "telegram_upload": "telegram-upload", "telegram_send": "telegram-send",
         "telegram_text": "telegram-text", "bs4": "beautifulsoup4", "requests": "requests",
         "yaml": "PyYAML", "dotenv": "python-dotenv", "dateutil": "python-dateutil", "flask": "Flask",
         "django": "Django", "sqlalchemy": "SQLAlchemy"}
# Termux-এ এগুলো pkg দিয়ে ভালো install হয়
PKG = {"PIL": "python-pillow", "numpy": "python-numpy", "psutil": "python-psutil", "cv2": "opencv-python"}
JS_BUILTIN = set("assert buffer child_process cluster crypto dns events fs http http2 https net os path "
                 "process querystring readline stream timers tls url util vm worker_threads zlib".split())

def sh(cmd, cwd):
    try:
        return subprocess.call(cmd, cwd=cwd)
    except KeyboardInterrupt:
        sys.exit("\nবন্ধ করা হলো")

def need(tool, pkg, cwd):
    if not shutil.which(tool):
        sh(["pkg", "install", "-y", pkg], cwd)

def kind(path):
    ext = os.path.splitext(path)[1].lower()
    if ext in (".py", ".js", ".sh"):
        return ext[1:]
    text = open(path, encoding="utf-8", errors="ignore").read()
    if text.startswith("#!"):
        first = text.splitlines()[0]
        return "py" if "python" in first else "js" if "node" in first else "sh"
    try:
        tree = ast.parse(text)
        if any(isinstance(n, (ast.Import, ast.ImportFrom, ast.FunctionDef, ast.Call)) for n in ast.walk(tree)):
            return "py"
    except SyntaxError:
        pass
    return "js" if re.search(r"require\(|console\.log|^\s*(const|let) ", text, re.M) else "sh"

def py_packages(path, root, project):
    if project and os.path.exists(os.path.join(root, "requirements.txt")):
        sh([sys.executable, "-m", "pip", "install", "-r", "requirements.txt"], root)
        return
    local, mods = set(), set()
    for folder, dirs, files in os.walk(root) if project else [(root, os.listdir(root), [])]:
        local.update(dirs)
        local.update(f.rsplit(".", 1)[0] for f in files)
    targets = glob.glob(os.path.join(glob.escape(root), "**", "*.py"), recursive=True) if project else []
    for f in set(targets + [path]):
        if not os.path.isfile(f):
            continue
        try:
            tree = ast.parse(open(f, encoding="utf-8", errors="ignore").read())
        except SyntaxError:
            continue
        for n in ast.walk(tree):
            if isinstance(n, ast.Import):
                mods.update(a.name.split(".")[0] for a in n.names)
            elif isinstance(n, ast.ImportFrom) and n.level == 0:
                mods.add(n.module.split(".")[0])
    for m in sorted(mods - local - set(sys.stdlib_module_names)):
        if not importlib.util.find_spec(m):
            if m in PKG:
                sh(["pkg", "install", "-y", PKG[m]], root)
            elif m in NAMES:
                sh([sys.executable, "-m", "pip", "install", NAMES[m]], root)
            else:
                print(f"'{m}' list-এ নেই। নাম যাচাই করে দিন: add প্যাকেজ-নাম")

def js_packages(path, root):
    need("node", "nodejs", root)
    if os.path.exists(os.path.join(root, "package.json")):
        sh(["npm", "install"], root)
        return
    text = open(path, encoding="utf-8", errors="ignore").read()
    for m in set(re.findall(r"""(?:require\(|from\s+)\s*['"]([^'"./][^'"]*)['"]""", text)):
        parts = m.split("/")
        name = "/".join(parts[:2]) if m.startswith("@") else parts[0]
        if not name.startswith("node:") and name not in JS_BUILTIN:
            sh(["npm", "install", name], root)

def main_file(root):
    files = [os.path.join(d, f) for d, _, fs in os.walk(root) if "node_modules" not in d for f in fs]
    for name in ("main.py", "bot.py", "app.py", "index.js", "bot.js", "main.sh", "start.sh"):
        for f in files:
            if os.path.basename(f) == name:
                return f
    scripts = [f for f in files if f.endswith((".py", ".js", ".sh"))]
    if not scripts:
        sys.exit("কোনো script পাওয়া যায়নি")
    for i, f in enumerate(scripts, 1):
        print(i, os.path.relpath(f, root))
    return scripts[int(input("কোনটা চালাবেন? নম্বর: ")) - 1]

if len(sys.argv) > 1:
    path = os.path.abspath(sys.argv[1])
else:
    path = os.path.abspath(input("File-এর নাম (নতুন নাম দিলে nano খুলবে): ").strip())
    if not os.path.exists(path):
        need("nano", "nano", None)
        sh(["nano", path], None)

project = path.lower().endswith(".zip")
if project:
    dest = os.path.join(os.path.expanduser("~/projects"), os.path.basename(path)[:-4])
    with zipfile.ZipFile(path) as z:
        z.extractall(dest)
    path = main_file(dest)

root, k = os.path.dirname(path), kind(path)
print("Script:", {"py": "Python", "js": "Node.js", "sh": "Shell"}[k])
if k == "py":
    py_packages(path, root, project)
if k == "js":
    js_packages(path, root)
sh([{"py": sys.executable, "js": "node", "sh": "bash"}[k], path], root)
