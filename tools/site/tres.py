"""Text parser for Godot .tres resources and the GDScript literals they share.

The site manual is generated from these files so names and numbers stay tied
to the resources. This is a reader, not a Godot runtime: it understands the
literal forms that show up in this repo's data and in the const tables the
manual quotes.
"""

from __future__ import annotations

import re
from pathlib import Path


class ParseError(ValueError):
    pass


class LiteralParser:
	def __init__(self, text: str, at: int = 0) -> None:
		self.s = text
		self.i = at

	def skip(self) -> None:
		while self.i < len(self.s):
			c = self.s[self.i]
			if c in " \t\r\n":
				self.i += 1
				continue
			if c == "#":
				while self.i < len(self.s) and self.s[self.i] != "\n":
					self.i += 1
				continue
			break

	def peek(self) -> str:
		return self.s[self.i] if self.i < len(self.s) else ""

	def parse(self):
		self.skip()
		if self.i >= len(self.s):
			raise ParseError("unexpected end")
		c = self.peek()
		if c == '"':
			return self.string()
		if c == "&":
			self.i += 1
			self.skip()
			if self.peek() == '"':
				return self.string()
			raise ParseError("expected string after &")
		if c == "[":
			return self.array()
		if c == "{":
			return self.dict()
		if c == "-" or c.isdigit():
			return self.number()
		ident = self.ident()
		if ident == "true":
			return True
		if ident == "false":
			return False
		if ident in ("null", "nil"):
			return None
		self.skip()
		if ident in (
			"Array",
			"PackedStringArray",
			"PackedFloat32Array",
			"PackedInt32Array",
			"PackedColorArray",
			"PackedVector2Array",
			"PackedByteArray",
		):
			if self.peek() == "[":
				self._skip_brackets()
				self.skip()
			if self.peek() == "(":
				args = self._args()
				if len(args) == 1:
					return args[0]
				return args
		if self.peek() == "(":
			return self.call(ident)
		return ident

	def string(self) -> str:
		self.i += 1
		out: list[str] = []
		while self.i < len(self.s):
			c = self.s[self.i]
			if c == "\\":
				self.i += 1
				esc = self.s[self.i] if self.i < len(self.s) else ""
				out.append({"n": "\n", "t": "\t", "r": "\r", '"': '"', "\\": "\\"}.get(esc, esc))
				self.i += 1
				continue
			if c == '"':
				self.i += 1
				return "".join(out)
			out.append(c)
			self.i += 1
		raise ParseError("unterminated string")

	def number(self):
		start = self.i
		if self.peek() == "-":
			self.i += 1
		while self.peek().isdigit():
			self.i += 1
		if self.peek() == ".":
			self.i += 1
			while self.peek().isdigit():
				self.i += 1
		token = self.s[start : self.i]
		if "." in token:
			return float(token)
		return int(token)

	def ident(self) -> str:
		start = self.i
		while self.i < len(self.s) and (self.s[self.i].isalnum() or self.s[self.i] == "_"):
			self.i += 1
		if self.i == start:
			raise ParseError("expected identifier at %d" % self.i)
		return self.s[start : self.i]

	def array(self) -> list:
		self.i += 1
		out = []
		while True:
			self.skip()
			if self.peek() == "]":
				self.i += 1
				return out
			if self.peek() == ",":
				self.i += 1
				continue
			out.append(self.parse())

	def dict(self) -> dict:
		self.i += 1
		out = {}
		while True:
			self.skip()
			if self.peek() == "}":
				self.i += 1
				return out
			if self.peek() == ",":
				self.i += 1
				continue
			key = self.parse()
			self.skip()
			if self.peek() == ":":
				self.i += 1
			out[key] = self.parse()

	def call(self, name: str):
		args = self._args()
		if name == "ExtResource" and len(args) == 1:
			return {"ext": str(args[0])}
		if name == "SubResource" and len(args) == 1:
			return {"sub": str(args[0])}
		if name == "Color":
			return {"color": [float(a) for a in args]}
		if name == "Vector2":
			return {"v2": [float(a) for a in args]}
		if name == "Vector3":
			return {"v3": [float(a) for a in args]}
		return {"call": name, "args": args}

	def _args(self) -> list:
		if self.peek() != "(":
			raise ParseError("expected (")
		self.i += 1
		out = []
		while True:
			self.skip()
			if self.peek() == ")":
				self.i += 1
				return out
			if self.peek() == ",":
				self.i += 1
				continue
			out.append(self.parse())

	def _skip_brackets(self) -> None:
		depth = 0
		while self.i < len(self.s):
			c = self.s[self.i]
			if c == '"':
				self.string()
				continue
			if c == "[":
				depth += 1
			elif c == "]":
				depth -= 1
				self.i += 1
				if depth == 0:
					return
				continue
			self.i += 1
		raise ParseError("unterminated type brackets")


def parse_literal(text: str, at: int = 0):
	parser = LiteralParser(text, at)
	value = parser.parse()
	return value, parser.i


def parse_const(text: str, name: str):
	match = re.search(rf"\bconst {re.escape(name)}\b[^=]*=\s*", text)
	if match is None:
		raise ParseError("const %s not found" % name)
	value, _end = parse_literal(text, match.end())
	return value


def parse_enum(text: str, name: str) -> dict[int, str]:
	match = re.search(rf"enum {re.escape(name)} \{{(.*?)\}}", text, re.S)
	if match is None:
		raise ParseError("enum %s not found" % name)
	members: list[tuple[str, int | None]] = []
	for raw in match.group(1).splitlines():
		code = raw.split("##", 1)[0]
		for piece in code.split(","):
			line = piece.strip()
			if not line:
				continue
			if "=" in line:
				left, right = line.split("=", 1)
				members.append((left.strip(), int(right.strip())))
			else:
				members.append((line, None))
	out: dict[int, str] = {}
	auto = 0
	for member, explicit in members:
		value = auto if explicit is None else explicit
		out[value] = member
		auto = value + 1
	return out


_EXPORT = re.compile(
	r"^\s*@export(?:_[A-Za-z0-9]+(?:\([^)]*\))?)?\s+var\s+(\w+)\s*(?::[^=]+)?=\s*(.+?)\s*$"
)


def export_defaults(text: str) -> dict:
	defaults = {}
	for line in text.splitlines():
		# Defaults sit on one line in this repo. Skip group annotations.
		if "@export_group" in line or "@export_multiline" in line and "=" not in line:
			continue
		match = _EXPORT.match(line)
		if match is None:
			continue
		value, _end = parse_literal(match.group(2))
		defaults[match.group(1)] = value
	return defaults


_SECTION = re.compile(r"^\[(gd_resource|ext_resource|sub_resource|resource)([^\]]*)\]\s*$", re.M)


def _attrs(blob: str) -> dict[str, str]:
	return {key: value for key, value in re.findall(r'(\w+)="([^"]*)"', blob)}


def _assignments(body: str) -> dict:
	parser = LiteralParser(body, 0)
	fields = {}
	while True:
		parser.skip()
		if parser.i >= len(body):
			break
		start = parser.i
		while parser.i < len(body) and (body[parser.i].isalnum() or body[parser.i] in "_/"):
			parser.i += 1
		key = body[start : parser.i]
		if not key:
			raise ParseError("expected field near %r" % body[parser.i : parser.i + 40])
		parser.skip()
		if parser.peek() != "=":
			raise ParseError("expected = after %s" % key)
		parser.i += 1
		fields[key] = parser.parse()
	return fields


def parse_tres(text: str) -> dict:
	matches = list(_SECTION.finditer(text))
	if not matches:
		raise ParseError("not a tres resource")
	header = _attrs(matches[0].group(2))
	ext: dict[str, str] = {}
	subs: dict[str, dict] = {}
	main: dict = {}
	for index, match in enumerate(matches):
		kind = match.group(1)
		end = matches[index + 1].start() if index + 1 < len(matches) else len(text)
		body = text[match.end() : end]
		attrs = _attrs(match.group(2))
		if kind == "ext_resource":
			ext[attrs.get("id", "")] = attrs.get("path", "")
		elif kind == "sub_resource":
			fields = _assignments(body)
			fields["_id"] = attrs.get("id", "")
			subs[attrs.get("id", "")] = fields
		elif kind == "resource":
			main = _assignments(body)
	return {
		"script_class": header.get("script_class", ""),
		"ext": ext,
		"subs": subs,
		"fields": _resolve(main, ext, subs),
	}


def _resolve(value, ext: dict[str, str], subs: dict[str, dict]):
	if isinstance(value, dict):
		if set(value.keys()) == {"ext"}:
			return {"res": ext.get(value["ext"], "")}
		if set(value.keys()) == {"sub"}:
			block = subs.get(value["sub"], {})
			return _resolve(block, ext, subs)
		return {key: _resolve(item, ext, subs) for key, item in value.items()}
	if isinstance(value, list):
		return [_resolve(item, ext, subs) for item in value]
	return value


def load_tres(path: Path) -> dict:
	doc = parse_tres(path.read_text(encoding="utf-8"))
	doc["path"] = res_path(path)
	return doc


def res_path(path: Path) -> str:
	parts = path.as_posix().split("/")
	for folder in ("data", "src"):
		indexes = [index for index, part in enumerate(parts) if part == folder]
		if indexes:
			return "res://" + "/".join(parts[indexes[-1] :])
	return path.as_posix()


def repo_root_from(path: Path) -> Path:
	for parent in [path, *path.parents]:
		if (parent / "project.godot").is_file():
			return parent
	raise ParseError("project.godot not found above %s" % path)
