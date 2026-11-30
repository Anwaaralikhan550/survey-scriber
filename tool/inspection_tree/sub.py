"""CRLF-safe exact text replace: sub(path, old, new) - old/new written with \n, converted to the file's line ending."""
def sub(path, old, new, count=1):
    with open(path, encoding='utf8', newline='') as f:
        s = f.read()
    nl = '\r\n' if '\r\n' in s else '\n'
    o = old.replace('\r\n', '\n').replace('\n', nl)
    n = new.replace('\r\n', '\n').replace('\n', nl)
    if s.count(o) < 1:
        raise AssertionError(f'not found in {path}: {old[:80]!r}')
    if count == 1 and s.count(o) != 1:
        raise AssertionError(f'{s.count(o)} matches in {path}: {old[:80]!r}')
    s = s.replace(o, n)
    with open(path, 'w', encoding='utf8', newline='') as f:
        f.write(s)
