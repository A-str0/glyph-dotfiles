"use strict";

const { test } = require("node:test");
const assert = require("node:assert/strict");

const { parsePowered, parseDevices } = require("../logic/bt.js");

// Живой фиксатор: `bluetoothctl show` (снято 2026-11-30), укорочен до
// значимых строк — парсер ищет только Powered.
const SHOW_ON = [
  "Controller 38:D5:7A:E6:B0:3E (public)",
  "\tName: arch-magesty",
  "\tAlias: arch-magesty",
  "\tPowered: yes",
  "\tDiscoverable: no",
  "\tPairable: no",
].join("\n");

test("parsePowered: Powered: yes → true", () => {
  assert.equal(parsePowered(SHOW_ON), true);
});

test("parsePowered: Powered: no → false", () => {
  const text = SHOW_ON.replace("Powered: yes", "Powered: no");
  assert.equal(parsePowered(text), false);
});

test("parsePowered: строки Powered нет → null (нет контроллера)", () => {
  assert.equal(parsePowered("Waiting to connect to bluetoothd...\n"), null);
  assert.equal(parsePowered(""), null);
  assert.equal(parsePowered(undefined), null);
});

// --- parseDevices: `bluetoothctl devices` / `bluetoothctl devices Connected`. ---

test("parseDevices: два устройства, имя с пробелами сохраняется", () => {
  const text = [
    "Device E4:7C:F9:01:02:03 WH-1000XM4",
    "Device AA:BB:CC:DD:EE:FF JBL Flip 5",
  ].join("\n");
  const devices = parseDevices(text);
  assert.deepEqual(devices, [
    { mac: "E4:7C:F9:01:02:03", name: "WH-1000XM4" },
    { mac: "AA:BB:CC:DD:EE:FF", name: "JBL Flip 5" },
  ]);
});

test("parseDevices: mac в нижнем регистре нормализуется к верхнему", () => {
  const devices = parseDevices("Device ab:0c:de:12:34:56 Tiny\n");
  assert.equal(devices.length, 1);
  assert.equal(devices[0].mac, "AB:0C:DE:12:34:56");
});

test("parseDevices: пустой список и мусор → []", () => {
  assert.deepEqual(parseDevices(""), []);
  assert.deepEqual(parseDevices("\n"), []);
  assert.deepEqual(parseDevices("Missing device address argument\n"), []);
  assert.deepEqual(parseDevices(undefined), []);
});

test("parseDevices: строка без адреса-паттерна не устройство", () => {
  assert.deepEqual(parseDevices("Device not-an-address Name\n"), []);
});
