// Run with: node --test web/sign/core.test.js
const test = require("node:test");
const assert = require("node:assert/strict");
const S = require("./core.js");

const base = "chain=onyx-1&pkg=gno.land%2Fr%2Fbob%2Fbricks%2Fv0&func=Transfer&arg=g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5&name=to&arg=100&name=amount&gas=10000000";

test("parses a link from p/bob/action", () => {
  const { call, error } = S.parse("?" + base);
  assert.equal(error, undefined);
  assert.equal(call.chain, "onyx-1");
  assert.equal(call.net.rpc, "https://rpc.onyx.testnets.gno.land");
  assert.equal(call.pkg, "gno.land/r/bob/bricks/v0");
  assert.deepEqual(call.args, [{ value: "g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5", name: "to" }, { value: "100", name: "amount" }]);
  assert.equal(call.gas, 10000000);
  assert.equal(call.send, "");
});

test("accepts a hyphenated namespace", () => {
  const { call, error } = S.parse("?" + base.replace("%2Fbob%2F", "%2Fnym-bobkit001%2F"));
  assert.equal(error, undefined);
  assert.equal(call.pkg, "gno.land/r/nym-bobkit001/bricks/v0");
});

test("refuses links it does not fully understand", () => {
  const bad = {
    "unknown chain": base.replace("onyx-1", "evil-1"),
    "inherited name __proto__": base.replace("onyx-1", "__proto__"),
    "inherited name toString": base.replace("onyx-1", "toString"),
    "inherited name constructor": base.replace("onyx-1", "constructor"),
    "no chain": base.replace("chain=onyx-1&", ""),
    "p package": base.replace("%2Fr%2F", "%2Fp%2F"),
    "path traversal": base.replace("bricks", "..%2Fx"),
    "segment starts with a hyphen": base.replace("bob", "-bob"),
    "unexported func": base.replace("Transfer", "transfer"),
    "extra param": base + "&rpc=https%3A%2F%2Fevil.example",
    "double func": base + "&func=Drain",
    "names mismatch": base + "&arg=x",
    "bad send": base + "&send=lots",
    "gas range": base.replace("gas=10000000", "gas=2000000000"),
    "gas text": base.replace("gas=10000000", "gas=1e9"),
  };
  for (const [what, q] of Object.entries(bad)) {
    assert.ok(S.parse("?" + q).error, what);
  }
  assert.ok(S.parse("?" + base + "&arg=" + "x".repeat(1100) + "&name=z").error, "long arg");
});

test("keeps argument text exactly", () => {
  const v = `a&b=c#d "x" <script>`;
  const { call } = S.parse("?" + base.replace("arg=100", "arg=" + encodeURIComponent(v)));
  assert.equal(call.args[1].value, v);
});

const funcs = [
  { FuncName: "Transfer", Params: [
    { Name: "cur", Type: "interface {.seal func(); Previous func() .uverse.realm}" },
    { Name: "to", Type: ".uverse.address" },
    { Name: "amount", Type: "int64" },
  ] },
  { FuncName: "Claim", Params: [{ Name: "cur", Type: "interface {Previous func() .uverse.realm}" }] },
];

test("matches the call against the chain's functions", () => {
  const { call } = S.parse("?" + base);
  const m = S.matchFunc(funcs, call);
  assert.equal(m.error, undefined);
  assert.deepEqual(m.fields.map((f) => [f.name, f.type, f.warning]), [["to", ".uverse.address", ""], ["amount", "int64", ""]]);
  assert.match(S.matchFunc(funcs, { ...call, func: "Drain" }).error, /no exported function Drain/);
  assert.match(S.matchFunc(funcs, { ...call, args: [call.args[0]] }).error, /takes 2 arguments, the link gives 1/);
  assert.equal(S.matchFunc(funcs, { ...call, func: "Claim", args: [] }).fields.length, 0);
  assert.ok(S.matchFunc(null, call).error);
});

test("warns about values that cannot parse as their type", () => {
  assert.equal(S.checkType("int64", "-5"), "");
  assert.ok(S.checkType("int64", "5.5"));
  assert.ok(S.checkType("uint64", "-1"));
  assert.ok(S.checkType("bool", "yes"));
  assert.equal(S.checkType("bool", "true"), "");
  assert.ok(S.checkType(".uverse.address", "g1short"));
  assert.equal(S.checkType("string", "anything"), "");
});

test("fees follow the gas price with a 10% margin", () => {
  const p = S.parseGasPrice({ gas: "1000", price: "1ugnot" });
  assert.deepEqual(p, { gas: "1000", amount: "1" });
  assert.equal(S.fee(10000000, p), 11000n);
  assert.equal(S.fee(1, p), 2n);
  assert.equal(S.parseGasPrice({ gas: "1000", price: "1uatom" }), null);
  assert.equal(S.parseGasPrice(null), null);
});

test("formats coins", () => {
  assert.equal(S.formatCoins(""), "none");
  assert.equal(S.formatCoins("1500000ugnot"), "1.5 GNOT");
  assert.equal(S.formatCoins("1234000000ugnot,5foo"), "1,234 GNOT + 5 foo");
  assert.equal(S.ugnotIn("5ugnot,7foo,3ugnot"), 8n);
});

test("checks integer ranges", () => {
  assert.equal(S.checkType("uint8", "255"), "");
  assert.match(S.checkType("uint8", "256"), /Out of range/);
  assert.equal(S.checkType("int8", "-128"), "");
  assert.match(S.checkType("int8", "-129"), /Out of range/);
  assert.equal(S.checkType("int64", "9223372036854775807"), "");
  assert.match(S.checkType("int64", "9223372036854775808"), /Out of range/);
  assert.match(S.checkType("int", "9223372036854775808"), /Out of range/);
  assert.equal(S.checkType("uint64", "18446744073709551615"), "");
  assert.match(S.checkType("uint", "18446744073709551616"), /Out of range/);
  assert.match(S.checkType("uint", "-1"), /negative/);
  assert.match(S.checkType("int", "1".repeat(50)), /whole number/);
});

// A fake network: each node answers /status from `nodes` and ABCI queries
// with its own name, or fails when its entry is "down".
function fakeFetch(nodes, calls = []) {
  return async (url, opts) => {
    const base = url.replace(/\/status$/, "");
    const node = nodes[base];
    calls.push(url);
    if (node === "down") throw new TypeError("Failed to fetch");
    if (url.endsWith("/status")) return { ok: true, json: async () => ({ result: { sync_info: node } }) };
    return { ok: true, json: async () => ({ result: { response: { ResponseBase: { Data: btoa(base), Error: null } } } }) };
  };
}

const NET = { rpc: "https://main", alt: ["https://alt"] };
const fresh = (height) => ({ latest_block_height: String(height), latest_block_time: new Date().toISOString(), catching_up: false });

test("judges node health", () => {
  const now = Date.parse("2026-12-10T20:00:00Z");
  const st = (sync) => ({ result: { sync_info: sync } });
  assert.equal(S.nodeHealth(st({ latest_block_height: "9", latest_block_time: "2026-12-10T19:59:50Z", catching_up: false }), now).healthy, true);
  assert.equal(S.nodeHealth(st({ latest_block_height: "9", latest_block_time: "2026-12-10T19:59:50Z", catching_up: true }), now).healthy, false);
  assert.equal(S.nodeHealth(st({ latest_block_height: "9", latest_block_time: "2026-12-10T12:53:19Z", catching_up: false }), now).healthy, false);
  assert.equal(S.nodeHealth({}, now), null);
});

test("picks the first healthy node, else the one furthest along", () => {
  const h = (healthy, height) => ({ healthy, height });
  assert.equal(S.pickRpc([{ url: "a", health: h(true, 5) }, { url: "b", health: h(true, 9) }]), "a");
  assert.equal(S.pickRpc([{ url: "a", health: h(false, 5) }, { url: "b", health: h(true, 9) }]), "b");
  assert.equal(S.pickRpc([{ url: "a", health: null }, { url: "b", health: h(true, 9) }]), "b");
  assert.equal(S.pickRpc([{ url: "a", health: h(false, 5) }, { url: "b", health: h(false, 9) }]), "b");
  assert.equal(S.pickRpc([{ url: "a", health: null }, { url: "b", health: null }]), "a");
  assert.deepEqual(S.rpcCandidates(NET), ["https://main", "https://alt"]);
  assert.deepEqual(S.rpcCandidates({ rpc: "x" }), ["x"]);
});

test("uses the main node while it is healthy", async () => {
  const rpc = S.rpcClient(NET, fakeFetch({ "https://main": fresh(10), "https://alt": fresh(10) }));
  assert.equal(atob((await rpc.abci("vm/qfuncs", "x")).Data), "https://main");
});

test("uses the spare node when the main one is behind or down", async () => {
  const stuck = { latest_block_height: "10", latest_block_time: "2026-12-10T12:53:19Z", catching_up: true };
  let rpc = S.rpcClient(NET, fakeFetch({ "https://main": stuck, "https://alt": fresh(99) }));
  assert.equal(await rpc.url(), "https://alt");
  rpc = S.rpcClient(NET, fakeFetch({ "https://main": "down", "https://alt": fresh(99) }));
  assert.equal(atob((await rpc.abci("p")).Data), "https://alt");
});

test("goes back to the main node when the spare one fails mid-session", async () => {
  const stuck = { latest_block_height: "1", latest_block_time: "2026-12-10T12:53:19Z", catching_up: true };
  const nodes = { "https://main": stuck, "https://alt": fresh(99) };
  const rpc = S.rpcClient(NET, fakeFetch(nodes));
  assert.equal(await rpc.url(), "https://alt");
  nodes["https://alt"] = "down";
  nodes["https://main"] = fresh(120);
  assert.equal(atob((await rpc.abci("p")).Data), "https://main");
});

test("reports the error when every node is down", async () => {
  const rpc = S.rpcClient(NET, fakeFetch({ "https://main": "down", "https://alt": "down" }));
  await assert.rejects(rpc.abci("p"), /Failed to fetch/);
});

test("does not probe a network with one node", async () => {
  const calls = [];
  const rpc = S.rpcClient({ rpc: "https://only" }, fakeFetch({ "https://only": fresh(1) }, calls));
  await rpc.abci("p");
  assert.deepEqual(calls, ["https://only"]);
});

const BRICKS = "gno.land/r/nym-bobkit001/bricks/v0";
const ADDR = "g14lpz6g9luwla7z9gnx4dr3mnew5w980p6eszew";
const OTHER = "g1x4z24q2v95kct7yf7ez8g5kkysl58tnkez2gc9";

test("builds the token lookup only for valid realm paths", () => {
  assert.match(S.tokenKeyQuery(BRICKS), /Iterate\("gno\.land\/r\/nym-bobkit001\/bricks\/v0\.", "gno\.land\/r\/nym-bobkit001\/bricks\/v0\/"/);
  assert.equal(S.tokenKeyQuery('gno.land/r/x") + evil("'), "");
  assert.equal(S.tokenSymbol(BRICKS, BRICKS + ".BRICK"), "BRICK");
  assert.equal(S.tokenSymbol(BRICKS, "gno.land/r/other.BRICK"), "");
  assert.equal(S.tokenSymbol(BRICKS, BRICKS + '.X").Burn("'), "");
  assert.equal(S.tokenSymbol(BRICKS, ""), "");
});

test("reads qeval answers", () => {
  assert.equal(S.qevalValue('("gno.land/r/a.B" string)\n'), "gno.land/r/a.B");
  assert.equal(S.qevalValue("(6 int)"), 6);
  assert.equal(S.qevalValue('("" string)'), "");
  assert.equal(S.qevalValue("nonsense"), null);
});

test("formats token amounts", () => {
  assert.equal(S.formatUnits("5000000", 6), "5");
  assert.equal(S.formatUnits("1500000", 6), "1.5");
  assert.equal(S.formatUnits("1234567000000", 6), "1,234,567");
  assert.equal(S.formatUnits("7", 0), "7");
  assert.equal(S.formatUnits("-1", 6), "");
});

test("describes standard token calls in words", () => {
  const brick = { symbol: "BRICK", decimals: 6 };
  const f = (type, value) => ({ type, value, warning: "" });
  assert.deepEqual(S.tokenEffect("Transfer", [f("string", ADDR), f("int64", "5000000")], brick),
    { label: "Tokens sent", text: `5 BRICK from your account to ${ADDR}` });
  assert.equal(S.tokenEffect("Approve", [f(".uverse.address", OTHER), f("int64", "2500000")], brick).text,
    `${OTHER} may spend up to 2.5 BRICK from your account`);
  assert.equal(S.tokenEffect("TransferFrom", [f("address", OTHER), f("address", ADDR), f("int64", "1000000")], brick).text,
    `1 BRICK from ${OTHER} to ${ADDR}, from an allowance given to you`);
  // Not the standard shape: no description.
  assert.equal(S.tokenEffect("Transfer", [f("string", "not an address"), f("int64", "5")], brick), null);
  assert.equal(S.tokenEffect("Transfer", [f("int64", "5"), f("string", ADDR)], brick), null);
  assert.equal(S.tokenEffect("Claim", [], brick), null);
  assert.equal(S.tokenEffect("Transfer", [f("string", ADDR), { type: "int64", value: "x", warning: "bad" }], brick), null);
});
