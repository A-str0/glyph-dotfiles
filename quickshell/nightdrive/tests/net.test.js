"use strict";

const { test } = require("node:test");
const assert = require("node:assert/strict");

const { parseNetworks, parseAdapterPowered, parseStationRssi, signalBars, signalQuality } = require("../logic/net.js");

// Живой фиксатор: `iwctl station wlan0 get-networks` после ansi.stripAnsi
// (снято 2026-11-30, сеть Xiaomi_83FC подключена, psk, сигнал 4 звезды).
const LIVE = [
  "                               Available networks                              ",
  "--------------------------------------------------------------------------------",
  "      Network name                      Security            Signal",
  "--------------------------------------------------------------------------------",
  "  >   Xiaomi_83FC                       psk                 ****    ",
  "",
].join("\n");

test("parseNetworks: живой вывод — текущая сеть с маркером и psk", () => {
  const nets = parseNetworks(LIVE);
  assert.equal(nets.length, 1);
  assert.deepEqual(nets[0], { ssid: "Xiaomi_83FC", security: "psk", signal: 4, connected: true });
});

test("parseNetworks: несколько сетей — маркер только у подключённой", () => {
  const text = [
    "--------------------------------------------------------------------------------",
    "  >   HomeNet                        psk                 ***    ",
    "      CoffeeShop                     open                **    ",
    "      OfficeNet                      8021x               *    ",
    "",
  ].join("\n");
  const nets = parseNetworks(text);
  assert.equal(nets.length, 3);
  assert.deepEqual(nets.map(n => [n.ssid, n.security, n.connected]),
    [["HomeNet", "psk", true], ["CoffeeShop", "open", false], ["OfficeNet", "8021x", false]]);
  assert.equal(nets[2].signal, 1);
});

test("parseNetworks: заголовки и разделители не попадают в данные", () => {
  assert.deepEqual(parseNetworks(LIVE.slice(0, 4)), []);
  assert.deepEqual(parseNetworks(""), []);
  assert.deepEqual(parseNetworks("Device wlan1 not found.\nNo station on device: 'wlan1'\n"), []);
});

test("parseNetworks: не-строка → []", () => {
  assert.deepEqual(parseNetworks(undefined), []);
  assert.deepEqual(parseNetworks(42), []);
});

test("parseNetworks: sae-сеть (WPA3) распознаётся", () => {
  const text = "      NewRouter                       sae                 ****    \n";
  const nets = parseNetworks(text);
  assert.equal(nets.length, 1);
  assert.equal(nets[0].security, "sae");
});

// --- parseAdapterPowered: `iwctl adapter phy0 show`. ---

// Живой фиксатор (снято 2026-11-30; звёздочка — маркер Settable).
const ADAPTER_ON = [
  "                                 Adapter: phy0                                 ",
  "--------------------------------------------------------------------------------",
  "  Settable  Property           Value",
  "--------------------------------------------------------------------------------",
  "            Name               phy0",
  "         *  Powered            on",
  "            Vendor             Qualcomm Technologies, Inc",
  "",
].join("\n");

test("parseAdapterPowered: включённый адаптер → true", () => {
  assert.equal(parseAdapterPowered(ADAPTER_ON), true);
});

test("parseAdapterPowered: выключенный адаптер → false", () => {
  const text = ADAPTER_ON.replace("*  Powered            on", "   Powered            off");
  assert.equal(parseAdapterPowered(text), false);
});

test("parseAdapterPowered: строки Powered нет → null", () => {
  assert.equal(parseAdapterPowered(""), null);
  assert.equal(parseAdapterPowered(undefined), null);
});

// --- parseStationRssi / signalBars: `iwctl station wlan0 show`, Q2 —
// палочки сигнала в строке-легенде (тихий HUD, 2026-12-01). ---

// Живой фиксатор: фрагмент реального вывода (снято 2026-12-01, подключено к
// Xiaomi_83FC, RSSI -49 dBm).
const STATION_SHOW = [
  "                                 Station: wlan0                                 ",
  "--------------------------------------------------------------------------------",
  "  State                connected",
  "  Connected network    Xiaomi_83FC",
  "  RSSI                 -49 dBm",
  "",
].join("\n");

test("parseStationRssi: живой вывод подключённой станции → -49", () => {
  assert.equal(parseStationRssi(STATION_SHOW), -49);
});

test("parseStationRssi: нет строки RSSI → null", () => {
  const noRssi = STATION_SHOW.split("\n").filter(l => !l.includes("RSSI")).join("\n");
  assert.equal(parseStationRssi(noRssi), null);
  assert.equal(parseStationRssi(""), null);
  assert.equal(parseStationRssi(undefined), null);
  assert.equal(parseStationRssi(42), null);
});

test("parseStationRssi: отрицательные и отвязанные значения dBm", () => {
  assert.equal(parseStationRssi("  RSSI                 -85 dBm\n"), -85);
  // Мусор вместо числа — не матчится → null (у вызывающего — прежнее значение).
  assert.equal(parseStationRssi("  RSSI                 weak dBm\n"), null);
});

test("signalBars: пороги -60/-70 → 3/2/1 палочки", () => {
  assert.equal(signalBars(-49), 3);
  assert.equal(signalBars(-60), 3);
  assert.equal(signalBars(-61), 2);
  assert.equal(signalBars(-70), 2);
  assert.equal(signalBars(-71), 1);
  assert.equal(signalBars(-90), 1);
});

test("signalBars: не-число/нет данных → 0 (палочки скрыты)", () => {
  assert.equal(signalBars(null), 0);
  assert.equal(signalBars(undefined), 0);
  assert.equal(signalBars("-49"), 0);
  assert.equal(signalBars(NaN), 0);
});

// --- signalQuality: качество сигнала «полоски+%» (Q9, 2026-12-01) ---

test("signalQuality: линейное 2·(rssi+100) с clamp 0..100", () => {
  assert.equal(signalQuality(-30), 100); // 140 → clamp 100
  assert.equal(signalQuality(-50), 100);
  assert.equal(signalQuality(-60), 80);
  assert.equal(signalQuality(-65), 70);
  assert.equal(signalQuality(-70), 60);
  assert.equal(signalQuality(-80), 40);
  assert.equal(signalQuality(-90), 20);
  assert.equal(signalQuality(-100), 0); // clamp снизу
  assert.equal(signalQuality(-110), 0);
});

test("signalQuality: неизвестный rssi → null («--%»)", () => {
  assert.equal(signalQuality(0), null);
  assert.equal(signalQuality(5), null);
  assert.equal(signalQuality(undefined), null);
  assert.equal(signalQuality(null), null);
  assert.equal(signalQuality("-49"), null);
  assert.equal(signalQuality(NaN), null);
});
