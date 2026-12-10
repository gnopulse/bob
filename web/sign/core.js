// Pure logic of the Bob signing page: reading the link, checking it, and
// working out fees, plus the RPC client both pages use. No DOM, and the
// client takes its fetch as a parameter, so it all runs under node --test.
// The rules match p/bob/action/v0; a link that would be refused there is
// refused here too.

(function (root) {
  "use strict";

  // The only chains the page signs for. A link cannot add one, so it can
  // never point the wallet at an RPC endpoint of its choosing. Keep in step
  // with p/bob/action/v0/chains.gno (scripts/check_networks.py checks).
  // alt lists spare RPC nodes the page reads from when the main one is down
  // or behind; the wallet still broadcasts through its own node.
  const NETWORKS = {
    "gnoland-1": { name: "gno.land", web: "https://gno.land", rpc: "https://rpc.gno.land", mainnet: true },
    "onyx-1": { name: "Onyx testnet", web: "https://onyx.testnets.gno.land", rpc: "https://rpc.onyx.testnets.gno.land", alt: ["https://rpc.onyx-1.gno.aviaone.com"], mainnet: false },
    "dev": { name: "Local gnodev", web: "http://127.0.0.1:8888", rpc: "http://127.0.0.1:26657", mainnet: false },
  };

  const LIMITS = { args: 16, argLen: 1024, pkgLen: 256, funcLen: 64, gasMax: 1000000000, defaultGas: 30000000 };

  function validPkg(p) {
    if (typeof p !== "string" || p.length > LIMITS.pkgLen || !p.startsWith("gno.land/r/") || p.endsWith("/")) return false;
    return p.slice("gno.land/".length).split("/").every((seg) => /^[a-z][a-z0-9_-]*$/.test(seg));
  }

  function validFunc(f) {
    return typeof f === "string" && f.length <= LIMITS.funcLen && /^[A-Z][A-Za-z0-9_]*$/.test(f);
  }

  function validName(n) {
    return typeof n === "string" && n.length <= LIMITS.funcLen && /^[A-Za-z_][A-Za-z0-9_]*$/.test(n);
  }

  function validCoins(s) {
    if (typeof s !== "string" || s.length > 256) return false;
    return s.split(",").every((c) => /^[0-9]{1,30}[a-z/][a-z0-9/:._-]*$/.test(c));
  }

  // parse reads a signing link's query string into a call, or returns the
  // reason it cannot be signed. Unknown parameters are an error: a link is
  // either exactly what Bob produces or it is refused.
  function parse(search) {
    const q = new URLSearchParams(search);
    const known = new Set(["chain", "pkg", "func", "arg", "name", "send", "gas"]);
    for (const k of q.keys()) {
      if (!known.has(k)) return { error: `Unknown parameter "${k}" in the link.` };
    }
    for (const k of ["chain", "pkg", "func", "send", "gas"]) {
      if (q.getAll(k).length > 1) return { error: `The link sets "${k}" more than once.` };
    }
    const chain = q.get("chain") || "";
    // Own properties only: "__proto__" or "toString" must not pass as a chain.
    const net = Object.prototype.hasOwnProperty.call(NETWORKS, chain) ? NETWORKS[chain] : undefined;
    if (!net) return { error: chain ? `Unknown chain "${chain}". This page signs for ${Object.keys(NETWORKS).join(", ")} only.` : "The link names no chain." };
    const pkg = q.get("pkg") || "";
    if (!validPkg(pkg)) return { error: "The link's realm path is not a valid gno.land/r/ path." };
    const func = q.get("func") || "";
    if (!validFunc(func)) return { error: "The link's function name is not an exported function." };
    const args = q.getAll("arg");
    const names = q.getAll("name");
    if (args.length > LIMITS.args) return { error: `The link has more than ${LIMITS.args} arguments.` };
    if (names.length !== 0 && names.length !== args.length) return { error: "The link's argument names do not match its arguments." };
    if (args.some((a) => a.length > LIMITS.argLen)) return { error: "An argument in the link is too long." };
    const send = q.get("send") || "";
    if (send && !validCoins(send)) return { error: "The link's amount to send is not valid coins." };
    const gasRaw = q.get("gas");
    let gas = LIMITS.defaultGas;
    if (gasRaw !== null) {
      if (!/^[0-9]{1,10}$/.test(gasRaw)) return { error: "The link's gas is not a number." };
      gas = Number(gasRaw);
    }
    if (gas < 1 || gas > LIMITS.gasMax) return { error: "The link's gas is out of range." };
    return {
      call: {
        chain, net, pkg, func, send, gas,
        args: args.map((value, i) => ({ value, name: validName(names[i] || "") ? names[i] : "" })),
      },
    };
  }

  // A realm parameter (the cur realm of a crossing function) is filled in
  // by the chain, not by the caller.
  function isRealmParam(p) {
    return typeof p.Type === "string" && p.Type.includes(".uverse.realm");
  }

  // matchFunc checks the call against the function list the chain returns
  // for the realm (vm/qfuncs) and returns the parameters the caller fills,
  // with the chain's own names and types.
  function matchFunc(funcs, call) {
    if (!Array.isArray(funcs)) return { error: "The chain returned no functions for this realm." };
    const fn = funcs.find((f) => f && f.FuncName === call.func);
    if (!fn) return { error: `The realm has no exported function ${call.func}.` };
    const params = (fn.Params || []).filter((p) => !isRealmParam(p));
    if (params.length !== call.args.length) {
      return { error: `${call.func} takes ${params.length} argument${params.length === 1 ? "" : "s"}, the link gives ${call.args.length}.` };
    }
    const fields = params.map((p, i) => {
      const value = call.args[i].value;
      return { name: p.Name, type: p.Type, value, warning: checkType(p.Type, value), linkName: call.args[i].name };
    });
    return { fields };
  }

  // checkType warns when a value cannot parse as the parameter's type, so
  // the visitor sees it before paying for a call that will fail.
  function checkType(type, v) {
    const int = /^(u?)int(8|16|32|64)?$/.exec(type);
    if (int) {
      if (!/^-?[0-9]+$/.test(v) || v.length > 40) return `Not a whole number, but ${type} expects one.`;
      const unsigned = int[1] === "u";
      if (unsigned && v.startsWith("-")) return `${type} cannot be negative.`;
      // int and uint are 64 bits in gno.
      const bits = BigInt(int[2] || 64);
      const n = BigInt(v);
      const lo = unsigned ? 0n : -(1n << (bits - 1n));
      const hi = unsigned ? (1n << bits) - 1n : (1n << (bits - 1n)) - 1n;
      if (n < lo || n > hi) return `Out of range for ${type} (${lo} to ${hi}).`;
      return "";
    }
    if (type === "bool") return v === "true" || v === "false" ? "" : "bool expects true or false.";
    if (type === "float32" || type === "float64") return /^-?[0-9]+(\.[0-9]+)?([eE][-+]?[0-9]+)?$/.test(v) ? "" : `Not a number, but ${type} expects one.`;
    if (type === ".uverse.address" || type === "address") return /^g1[02-9ac-hj-np-z]{38}$/.test(v) ? "" : "Not a gno address (g1…).";
    return "";
  }

  // fee is the fee to offer for gas at the chain's gas price, with a 10%
  // margin because the price can rise between this page and the block.
  function fee(gas, price) {
    const g = BigInt(price.gas);
    const a = BigInt(price.amount);
    if (g <= 0n) return 1n;
    const exact = (BigInt(gas) * a + g - 1n) / g;
    return (exact * 11n + 9n) / 10n;
  }

  // parseGasPrice reads auth/gasprice: {"gas":"1000","price":"1ugnot"}.
  function parseGasPrice(obj) {
    const m = /^([0-9]+)ugnot$/.exec((obj && obj.price) || "");
    const gas = obj && /^[0-9]+$/.test(obj.gas || "") ? obj.gas : "";
    if (!m || !gas) return null;
    return { gas, amount: m[1] };
  }

  // formatCoins writes ugnot as GNOT, other denoms as they are. It shows the
  // coins sent along with the call, not what the call itself moves: a token
  // transfer attaches none.
  function formatCoins(s) {
    if (!s) return "none";
    return s.split(",").map((c) => {
      const m = /^([0-9]+)(.+)$/.exec(c);
      if (!m) return c;
      return m[2] === "ugnot" ? `${formatUgnot(BigInt(m[1]))} GNOT` : `${m[1]} ${m[2]}`;
    }).join(" + ");
  }

  function formatUgnot(n) {
    const whole = n / 1000000n;
    const frac = (n % 1000000n).toString().padStart(6, "0").replace(/0+$/, "");
    const w = whole.toString().replace(/\B(?=(\d{3})+(?!\d))/g, ",");
    return frac ? `${w}.${frac}` : w;
  }

  function ugnotIn(send) {
    let total = 0n;
    for (const c of (send || "").split(",")) {
      const m = /^([0-9]+)ugnot$/.exec(c);
      if (m) total += BigInt(m[1]);
    }
    return total;
  }

  // A realm that registered exactly one token in grc20reg owns that token;
  // tokenKeyQuery finds its registry key (realm path + "." + symbol) with
  // one qeval. pkg must already have passed validPkg, so it holds no quotes.
  const GRC20REG = "gno.land/r/nt/grc20reg/v0";
  function tokenKeyQuery(pkg) {
    if (!validPkg(pkg)) return "";
    return `${GRC20REG}.func() string { k, n := "", 0; GetRegistry().Iterate("${pkg}.", "${pkg}/", func(key string, _ any) bool { k = key; n++; return n > 1 }); if n != 1 { return "" }; return k }()`;
  }

  // tokenSymbol reads the symbol out of a registry key for pkg, or "" when
  // the key is not one this page will put into a second query.
  function tokenSymbol(pkg, key) {
    if (typeof key !== "string" || !key.startsWith(pkg + ".")) return "";
    const sym = key.slice(pkg.length + 1);
    return /^[A-Za-z0-9_-]{1,32}$/.test(sym) ? sym : "";
  }

  // qevalValue reads a qeval answer such as ("BRICK" string) or (6 int).
  function qevalValue(raw) {
    const m = /^\((.*) (string|u?int(8|16|32|64)?)\)\s*$/s.exec(String(raw || "").trim());
    if (!m) return null;
    if (m[2] === "string") {
      try { return JSON.parse(m[1]); } catch { return null; }
    }
    return /^-?[0-9]+$/.test(m[1]) ? Number(m[1]) : null;
  }

  // formatUnits writes a token amount in whole tokens: 5000000 with 6
  // decimals is "5".
  function formatUnits(amount, decimals) {
    if (!/^[0-9]{1,40}$/.test(amount) || !Number.isInteger(decimals) || decimals < 0 || decimals > 30) return "";
    const n = BigInt(amount);
    const unit = 10n ** BigInt(decimals);
    const whole = (n / unit).toString().replace(/\B(?=(\d{3})+(?!\d))/g, ",");
    const frac = decimals ? (n % unit).toString().padStart(decimals, "0").replace(/0+$/, "") : "";
    return frac ? `${whole}.${frac}` : whole;
  }

  // The standard GRC20 entry points, by argument position, as in the
  // routes convention wallets use: Transfer(to, amount), Approve(spender,
  // amount), TransferFrom(from, to, amount).
  const TOKEN_CALLS = {
    Transfer: ["addr", "amount"],
    Approve: ["addr", "amount"],
    TransferFrom: ["addr", "addr", "amount"],
  };
  const isAddrType = (t) => t === ".uverse.address" || t === "address" || t === "string";
  const isAmountType = (t) => /^u?int(64)?$/.test(t);

  // tokenEffect says in words what a standard GRC20 call does, given the
  // checked fields and the realm's token, or returns null when the call does
  // not have that shape.
  function tokenEffect(func, fields, token) {
    const shape = TOKEN_CALLS[func];
    if (!shape || !token || !Array.isArray(fields) || fields.length !== shape.length) return null;
    for (let i = 0; i < shape.length; i++) {
      const f = fields[i];
      if (f.warning) return null;
      if (shape[i] === "addr" && !(isAddrType(f.type) && /^g1[02-9ac-hj-np-z]{38}$/.test(f.value))) return null;
      if (shape[i] === "amount" && !isAmountType(f.type)) return null;
    }
    const amount = formatUnits(fields[shape.length - 1].value, token.decimals);
    if (!amount) return null;
    const what = `${amount} ${token.symbol}`;
    if (func === "Transfer") return { label: "Tokens sent", text: `${what} from your account to ${fields[0].value}` };
    if (func === "Approve") return { label: "Allowance", text: `${fields[0].value} may spend up to ${what} from your account` };
    return { label: "Tokens moved", text: `${what} from ${fields[0].value} to ${fields[1].value}, from an allowance given to you` };
  }

  // A node serves the current chain when it is not catching up and its last
  // block is recent. Blocks come every few seconds on a live chain.
  const STALE_MS = 2 * 60 * 1000;
  const PROBE_MS = 5000;
  const QUERY_MS = 15000;

  // rpcCandidates lists a network's RPC nodes, the main one first.
  function rpcCandidates(net) {
    return [net.rpc].concat(Array.isArray(net.alt) ? net.alt : []);
  }

  // nodeHealth reads a node's /status answer into { height, healthy }.
  function nodeHealth(status, now) {
    const s = status && status.result && status.result.sync_info;
    if (!s) return null;
    const height = Number(s.latest_block_height) || 0;
    const age = now - Date.parse(s.latest_block_time);
    return { height, healthy: height > 0 && s.catching_up === false && age < STALE_MS };
  }

  // pickRpc chooses among probed nodes, given in candidate order: the first
  // healthy one; failing that, the one furthest along; failing that, the
  // main node, so a query can still report a real error.
  function pickRpc(probes) {
    const ok = probes.filter((p) => p.health);
    const healthy = ok.find((p) => p.health.healthy);
    if (healthy) return healthy.url;
    if (ok.length) return ok.reduce((a, b) => (b.health.height > a.health.height ? b : a)).url;
    return probes.length ? probes[0].url : "";
  }

  // rpcClient sends ABCI queries for a network to whichever of its nodes is
  // healthy. It probes once, and probes again after a query fails, so a node
  // that goes down mid-session is dropped. fetchImpl is injected for tests.
  function rpcClient(net, fetchImpl) {
    const get = fetchImpl || ((...a) => fetch(...a));
    const urls = rpcCandidates(net);
    let chosen = null;

    async function probe(url) {
      try {
        const res = await get(url + "/status", { signal: AbortSignal.timeout(PROBE_MS) });
        return { url, health: res.ok ? nodeHealth(await res.json(), Date.now()) : null };
      } catch {
        return { url, health: null };
      }
    }

    function choose() {
      if (!chosen) {
        chosen = urls.length === 1 ? Promise.resolve(urls[0]) : Promise.all(urls.map(probe)).then(pickRpc);
      }
      return chosen;
    }

    async function send(url, path, data) {
      const body = { jsonrpc: "2.0", id: 1, method: "abci_query", params: { path, data: data ? btoa(data) : "" } };
      const res = await get(url, { method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify(body), signal: AbortSignal.timeout(QUERY_MS) });
      if (!res.ok) throw new Error(`RPC answered ${res.status}`);
      const json = await res.json();
      const r = json && json.result && json.result.response && json.result.response.ResponseBase;
      if (!r) throw new Error("Unexpected RPC answer");
      return r;
    }

    // abci returns the query's ResponseBase. A node that cannot be reached
    // is replaced once; an error the chain itself returns is not retried.
    async function abci(path, data) {
      const url = await choose();
      try {
        return await send(url, path, data);
      } catch (err) {
        if (urls.length === 1) throw err;
        chosen = null;
        const next = await choose();
        if (next === url) throw err;
        return send(next, path, data);
      }
    }

    return { abci, url: choose };
  }

  const api = { NETWORKS, LIMITS, parse, matchFunc, checkType, fee, parseGasPrice, formatCoins, formatUgnot, ugnotIn, validPkg, validFunc, validCoins, isRealmParam, rpcCandidates, nodeHealth, pickRpc, rpcClient, tokenKeyQuery, tokenSymbol, qevalValue, formatUnits, tokenEffect };
  if (typeof module !== "undefined" && module.exports) module.exports = api;
  else root.BobSign = api;
})(typeof self !== "undefined" ? self : this);
