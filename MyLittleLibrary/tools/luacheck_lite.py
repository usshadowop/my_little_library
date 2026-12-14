# Very small Lua sanity check: tokenizes (skipping strings and comments) and checks that
# block keywords, brackets and parentheses balance. Not a full parser.
import re, sys

def tokens(src):
    i, n, line = 0, len(src), 1
    while i < n:
        c = src[i]
        if c == '\n': line += 1; i += 1; continue
        if src.startswith('--', i):
            m = re.match(r'--\[(=*)\[', src[i:])
            if m:
                end = src.find(']' + m.group(1) + ']', i)
                if end < 0: raise SyntaxError(f'unclosed long comment at line {line}')
                line += src.count('\n', i, end); i = end + len(m.group(1)) + 2; continue
            j = src.find('\n', i); i = n if j < 0 else j; continue
        m = re.match(r'\[(=*)\[', src[i:])
        if m:
            end = src.find(']' + m.group(1) + ']', i)
            if end < 0: raise SyntaxError(f'unclosed long string at line {line}')
            line += src.count('\n', i, end); i = end + len(m.group(1)) + 2; yield ('str', line); continue
        if c in '"\'':
            j = i + 1
            while j < n and src[j] != c:
                if src[j] == '\\': j += 1
                if src[j] == '\n': raise SyntaxError(f'newline in string at line {line}')
                j += 1
            if j >= n: raise SyntaxError(f'unclosed string at line {line}')
            i = j + 1; yield ('str', line); continue
        m = re.match(r'[A-Za-z_][A-Za-z0-9_]*', src[i:])
        if m: yield (m.group(0), line); i += len(m.group(0)); continue
        if src.startswith('//', i) or src.startswith('goto', i): raise SyntaxError(f'5.2+ syntax at line {line}')
        yield (c, line); i += 1

def check(path):
    src = open(path, encoding='utf-8-sig').read()
    stack = []
    prev = None
    for tok, line in tokens(src):
        if tok in ('function', 'if', 'do', 'repeat', '(', '[', '{'):
            # 'while'/'for' open with their 'do'
            stack.append((tok, line))
        elif tok == 'end':
            if not stack or stack[-1][0] not in ('function', 'if', 'do'):
                raise SyntaxError(f'{path}:{line}: unexpected end (open: {stack[-1] if stack else None})')
            stack.pop()
        elif tok == 'until':
            if not stack or stack[-1][0] != 'repeat': raise SyntaxError(f'{path}:{line}: unexpected until')
            stack.pop()
        elif tok in ')]}':
            want = {')': '(', ']': '[', '}': '{'}[tok]
            if not stack or stack[-1][0] != want:
                raise SyntaxError(f'{path}:{line}: unexpected {tok} (open: {stack[-1] if stack else None})')
            stack.pop()
        elif tok == 'then' and (not stack or stack[-1][0] != 'if'):
            pass
        prev = tok
    if stack: raise SyntaxError(f'{path}: unclosed {stack[-1]}')
    return True

ok = True
for p in sys.argv[1:]:
    try:
        check(p); print('ok  ', p)
    except SyntaxError as e:
        ok = False; print('FAIL', e)
sys.exit(0 if ok else 1)
