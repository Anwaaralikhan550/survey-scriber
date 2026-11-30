"""Text-level edits of a tree JSON (inspection_tree.json / valuation_tree.json) that leave every other byte alone.

The tree files are partly hand-formatted, so json.dumps cannot round-trip them. These helpers find an object by its
"id" and splice text in or out, keeping the file's own indentation and CRLF line endings.

  t = Tree('assets/property_inspection/inspection_tree.json')
  t.add_field_after('e5rd_have_other_defects', {'id': 'e5rd_other_text', 'label': 'Other', 'type': 'text', 'conditionalOn': 'e5rd_have_other_defects'})
  t.remove('e5rd_x')
  t.set('e5rd_x', 'label', 'new label')
  t.save()
"""
import json
import re


class Tree:
    def __init__(self, path):
        self.path = path
        with open(path, encoding='utf8', newline='') as f:
            self.raw = f.read()
        self.nl = '\r\n' if '\r\n' in self.raw else '\n'

    # ---- locating ----
    def _id_line(self, oid, nth=0):
        hits = [m for m in re.finditer(r'^([ \t]*)"id": "' + re.escape(oid) + r'",?\r?$', self.raw, flags=re.M)]
        if len(hits) <= nth:
            raise KeyError(f'id {oid!r} not found (hit {len(hits)})')
        return hits[nth]

    def span(self, oid, nth=0):
        """(start, end) of the object whose "id" is oid: start at its '{', end just after its matching '}'."""
        m = self._id_line(oid, nth)
        # walk back to the '{' that opens this object
        i = m.start()
        depth = 0
        pos = i
        while pos > 0:
            pos -= 1
            c = self.raw[pos]
            if c == '}':
                depth += 1
            elif c == '{':
                if depth == 0:
                    break
                depth -= 1
        start = pos
        depth = 0
        j = start
        in_str = False
        while j < len(self.raw):
            c = self.raw[j]
            if in_str:
                if c == '\\':
                    j += 1
                elif c == '"':
                    in_str = False
            else:
                if c == '"':
                    in_str = True
                elif c == '{':
                    depth += 1
                elif c == '}':
                    depth -= 1
                    if depth == 0:
                        return start, j + 1
            j += 1
        raise ValueError('unbalanced')

    def get(self, oid, nth=0):
        a, b = self.span(oid, nth)
        return json.loads(self.raw[a:b])

    def _line_start(self, pos):
        return self.raw.rfind('\n', 0, pos) + 1

    def _indent_of(self, pos):
        ls = self._line_start(pos)
        m = re.match(r'[ \t]*', self.raw[ls:])
        return m.group(0)

    # ---- editing ----
    def render(self, obj, indent):
        """Object as text, formatted like the rest of the file (2-space steps), first line without indent."""
        s = json.dumps(obj, indent=2, ensure_ascii=False)
        lines = s.split('\n')
        return (self.nl).join([lines[0]] + [indent + l for l in lines[1:]])

    def add_after(self, after_id, obj, nth=0):
        """Insert a sibling object right after the object with id after_id."""
        a, b = self.span(after_id, nth)
        ind = self._indent_of(a)
        text = ',' + self.nl + ind + self.render(obj, ind)
        self.raw = self.raw[:b] + text + self.raw[b:]

    def add_before(self, before_id, obj, nth=0):
        a, b = self.span(before_id, nth)
        ind = self._indent_of(a)
        text = self.render(obj, ind) + ',' + self.nl + ind
        self.raw = self.raw[:a] + text + self.raw[a:]

    def remove(self, oid, nth=0):
        """Remove the object and one adjoining comma."""
        a, b = self.span(oid, nth)
        # prefer the following comma; else the preceding one
        m = re.match(r',[ \t]*\r?\n[ \t]*', self.raw[b:])
        if m:
            self.raw = self.raw[:a] + self.raw[b + m.end():]
            return
        m2 = re.search(r',[ \t]*\r?\n[ \t]*$', self.raw[:a])
        if not m2:
            raise ValueError(f'{oid}: only child, cannot remove')
        self.raw = self.raw[:m2.start()] + self.raw[b:]

    def set(self, oid, key, value, nth=0):
        """Change a simple (string/bool/number) key of the object, directly under it."""
        a, b = self.span(oid, nth)
        body = self.raw[a:b]
        pat = re.compile(r'("' + re.escape(key) + r'": )("(?:[^"\\]|\\.)*"|true|false|null|-?\d+(?:\.\d+)?)')
        m = pat.search(body)
        if not m:
            raise KeyError(f'{oid}.{key} not found')
        self.raw = self.raw[:a] + body[:m.start(2)] + json.dumps(value, ensure_ascii=False) + body[m.end(2):] + self.raw[b:]

    def save(self):
        with open(self.path, 'w', encoding='utf8', newline='') as f:
            f.write(self.raw)
        json.loads(self.raw)  # must still parse


def _replace(self, oid, obj, nth=0):
    """Re-render the whole object with id oid from a dict (use get() first, change it, pass it back)."""
    a, b = self.span(oid, nth)
    ind = self._indent_of(a)
    self.raw = self.raw[:a] + self.render(obj, ind) + self.raw[b:]


Tree.replace = _replace
