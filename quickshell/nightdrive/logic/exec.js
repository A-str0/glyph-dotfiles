"use strict";

// Парсинг Exec из .desktop (launcher/Launcher.qml): чистая функция без this —
// работает и в node --test, и в QML import.
// (QML-import: `import "../logic/exec.js" as ExecLogic`; node: `require("./logic/exec.js")`.)

// Field codes Desktop Entry Spec (подстановки файлов/URL): лаунчер запускает
// приложение без аргументов, поэтому вырезаем коды до токенизации — иначе
// «--file=%f» оставил бы висячий %f внутри токена.
const FIELD_CODES = "fFuUdDnNickvm";

// parseExec(execString): аргументы команды в виде массива строк.
// Разбивка по пробелам/табам с учётом двойных кавычек.
function parseExec(execString) {
  if (typeof execString !== "string") return [];

  let stripped = "";
  for (let i = 0; i < execString.length; i++) {
    const ch = execString[i];
    if (ch === "%" && FIELD_CODES.indexOf(execString[i + 1]) !== -1) {
      i++; // пропускаем сам код
      continue;
    }
    stripped += ch;
  }

  const tokens = [];
  let current = "";
  let inQuotes = false;
  let started = false; // кавычки создают токен, даже если внутри пусто
  for (let i = 0; i < stripped.length; i++) {
    const ch = stripped[i];
    if (ch === '"') {
      inQuotes = !inQuotes;
      started = true;
    } else if (!inQuotes && (ch === " " || ch === "\t")) {
      if (started) {
        tokens.push(current);
        current = "";
        started = false;
      }
    } else {
      current += ch;
      started = true;
    }
  }
  if (started) tokens.push(current);
  return tokens;
}

if (typeof module !== "undefined") module.exports = { parseExec };
