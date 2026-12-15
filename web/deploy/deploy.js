// The Bob deploy page. It reads bundle.json, registers the namespace with
// r/sys/namereg/v0 and sends each package as a MsgAddPackage, each step
// signed in Adena. The chain is the record: every state shown is read back
// from it, never assumed from what Adena answered.

(function () {
  "use strict";
  const S = window.BobSign;
  const $ = (id) => document.getElementById(id);
  const show = (el, on = true) => { el.hidden = !on; };

  // Onyx by default; ?chain=dev runs the same steps against a local gnodev
  // and ?chain=gnoland-1 against mainnet, which has a bundle of its own.
  const asked = new URLSearchParams(location.search).get("chain");
  const chainId = asked === "dev" || asked === "gnoland-1" ? asked : "onyx-1";
  const net = S.NETWORKS[chainId];
  const bundleFile = chainId === "gnoland-1" ? "bundle-gnoland-1.json" : "bundle.json";
  // Storage deposit per byte of package code, measured on 2026-12-10: the
  // chain charges 100 ugnot per stored byte, and a package stores about 1.5
  // times its source size once parsed. Used only for the estimate shown.
  const DEPOSIT_PER_BYTE = 150;
  const NAMEREG = "gno.land/r/sys/namereg/v0";
  const REGISTER_GAS = 30000000;

  const state = { bundle: null, price: null, address: "", owner: "", hasRegistry: true, pkgs: [], busy: false };

  function status(msg, kind) {
    const el = $("status");
    el.textContent = msg || "";
    el.className = "status" + (kind ? " " + kind : "");
  }

  const rpc = S.rpcClient(net);

  async function abci(path, data) {
    const r = await rpc.abci(path, data);
    if (r.Error) throw new Error(String(r.Log || "query failed").split("\n")[0]);
    return r.Data ? atob(r.Data) : "";
  }

  async function exists(path) {
    try { await abci("vm/qfile", path); return true; } catch { return false; }
  }

  // pkgState is "live", "waiting" (sent, not yet enabled by an approver)
  // or "" (not on chain).
  async function pkgState(path) {
    if (await exists(path)) return "live";
    try {
      const parked = (await abci("vm/qinertpaths", path)).split("\n");
      if (parked.includes(path)) return "waiting";
    } catch { /* a chain without inert mode has no such query */ }
    return "";
  }

  // parkedHeight is the block height of the copy parked at path, or 0.
  async function parkedHeight(path) {
    try { return Number(JSON.parse(await abci("vm/qpkgmeta_json", path)).height) || 0; } catch { return 0; }
  }

  // nameOwner is the address that holds the namespace, or "".
  async function nameOwner(name) {
    const out = await abci("vm/qeval", `gno.land/r/sys/users.ResolveName("${name}")`);
    const m = /\("(g1[02-9ac-hj-np-z]{38})" \.uverse\.address\)/.exec(out) || /\((g1[02-9ac-hj-np-z]{38}) \.uverse\.address\)/.exec(out);
    return m ? m[1] : "";
  }

  async function sequence(address) {
    try {
      const acct = JSON.parse(await abci(`auth/accounts/${address}`));
      return Number((acct && acct.BaseAccount && acct.BaseAccount.sequence) || 0);
    } catch {
      return -1;
    }
  }

  async function balance(address) {
    try {
      const m = /"([0-9]+)ugnot"/.exec(await abci(`bank/balances/${address}`));
      return m ? BigInt(m[1]) : 0n;
    } catch {
      return null;
    }
  }

  const okStatus = (r) => r && (r.status === "success" || r.type === "ALREADY_CONNECTED" || r.code === 0);
  const refused = (r) => /reject|cancel|denied/i.test(`${(r && r.type) || ""} ${(r && r.message) || ""}`);

  async function ensureNetwork(a) {
    const acct = await a.GetAccount();
    if (!okStatus(acct) || !acct.data || !acct.data.address) throw new Error("Adena is locked. Unlock it and try again.");
    if (acct.data.chainId === chainId) return acct.data.address;
    status(`Asking Adena to switch to ${net.name}…`);
    let sw = await a.SwitchNetwork(chainId);
    if (!okStatus(sw) && sw && sw.type === "UNADDED_NETWORK") {
      status(`Asking Adena to add ${net.name}…`);
      const add = await a.AddNetwork({ chainId, chainName: net.name, rpcUrl: await rpc.url() });
      if (!okStatus(add)) throw new Error(refused(add) ? "You declined adding the network." : (add && add.message) || "Adena could not add the network.");
      sw = await a.SwitchNetwork(chainId);
    }
    if (!okStatus(sw)) throw new Error(refused(sw) ? "You declined switching networks." : (sw && sw.message) || "Adena could not switch networks.");
    const again = await a.GetAccount();
    if (!okStatus(again) || again.data.chainId !== chainId) throw new Error(`Adena is not on ${chainId}.`);
    return again.data.address;
  }

  // submit signs one message and resolves once the chain has it: Adena's
  // answer or the account's sequence moving, whichever comes first.
  async function submit(msg, gas) {
    const a = window.adena;
    const address = await ensureNetwork(a);
    if (address !== state.address) {
      setAccount(address);
      await refresh();
      throw new Error("Adena switched to another account. Check it above, then press the button again.");
    }
    const start = await sequence(address);
    const stop = { done: false };
    const seen = new Promise((resolve) => {
      const tick = async () => {
        if (stop.done) return;
        if (start >= 0 && (await sequence(address)) > start) { resolve("seen"); return; }
        setTimeout(tick, 2000);
      };
      setTimeout(tick, 2000);
    });
    status("Waiting for you to confirm in Adena…");
    try {
      const reply = a.DoContract({ messages: [msg], gasFee: Number(S.fee(gas, state.price)), gasWanted: gas, memo: "" });
      const res = await Promise.race([reply, seen]);
      if (res !== "seen" && (!res || res.status !== "success")) {
        throw new Error(refused(res) ? "You declined. Nothing was sent." : (res && res.message) || "The transaction failed.");
      }
    } finally {
      stop.done = true;
    }
  }

  function setAccount(address) {
    state.address = address;
    $("account").textContent = `Connected as ${address}`;
    show($("account"));
  }

  function pill(kind) {
    const el = document.createElement("span");
    el.className = "pill" + (kind ? " " + kind : "");
    el.textContent = kind === "live" ? "Live" : kind === "waiting" ? "Waiting for approval" : "Not sent";
    return el;
  }

  function renderPackages() {
    const list = $("pkgs");
    list.textContent = "";
    const nameReady = !state.hasRegistry || (state.owner && state.owner === state.address);
    let previousSent = true;
    state.bundle.packages.forEach((p, i) => {
      const st = state.pkgs[i] || "";
      const li = document.createElement("li");
      li.className = "pkg";
      const head = document.createElement("div");
      head.className = "pkg-head";
      const path = document.createElement("code");
      path.className = "pkg-path";
      path.textContent = `${i + 1}. ${p.path}`;
      head.append(path, pill(st));
      const meta = document.createElement("p");
      meta.className = "pkg-meta";
      meta.textContent = `package ${p.name} · ${p.files.length} files · ${p.bytes.toLocaleString()} bytes · gas up to ${p.gas.toLocaleString()} · SHA-256 ${p.sha256}`;
      li.append(head, meta);
      if (!st) {
        const b = document.createElement("button");
        b.type = "button";
        b.className = "primary";
        b.textContent = `Send ${p.path.split("/").slice(-2).join("/")}`;
        b.disabled = state.busy || !state.address || !nameReady || !previousSent || !state.price;
        b.addEventListener("click", () => sendPackage(i));
        li.append(b);
      } else if (st === "waiting") {
        // The submitter may replace their own parked copy, e.g. after the
        // review asks for a change.
        const b = document.createElement("button");
        b.type = "button";
        b.textContent = `Resend ${p.path.split("/").slice(-2).join("/")}`;
        b.title = "Replace the copy waiting for approval with this bundle's files. Only the account that sent it can do this.";
        b.disabled = state.busy || !state.address || !state.price;
        b.addEventListener("click", () => sendPackage(i, true));
        li.append(b);
      }
      const det = document.createElement("details");
      const sum = document.createElement("summary");
      sum.textContent = "Show every file";
      det.append(sum);
      det.addEventListener("toggle", () => {
        if (!det.open || det.dataset.filled) return;
        det.dataset.filled = "1";
        for (const f of p.files) {
          const box = document.createElement("div");
          box.className = "file";
          const name = document.createElement("div");
          name.className = "file-name";
          name.textContent = f.name;
          const pre = document.createElement("pre");
          pre.textContent = f.body;
          box.append(name, pre);
          det.append(box);
        }
      });
      li.append(det);
      list.append(li);
      previousSent = previousSent && st !== "";
    });
  }

  function renderName() {
    const ns = state.bundle.namespace;
    const el = $("name-state");
    const btn = $("register");
    show(btn, false);
    if (!state.hasRegistry) {
      el.textContent = "This chain has no name registry. Packages can be sent without registering.";
      el.className = "state";
    } else if (state.owner && state.owner === state.address) {
      el.textContent = `${ns} is yours.`;
      el.className = "state good";
    } else if (state.owner) {
      el.textContent = `${ns} belongs to ${state.owner}.${state.address ? " Connect that account to deploy." : ""}`;
      el.className = "state " + (state.address ? "bad" : "");
    } else {
      el.textContent = `${ns} is free.`;
      el.className = "state";
      show(btn);
      btn.disabled = state.busy || !state.address || !state.price;
    }
  }

  async function refresh() {
    const ns = state.bundle.namespace;
    state.hasRegistry = await exists(NAMEREG);
    state.owner = state.hasRegistry ? await nameOwner(ns).catch(() => "") : "";
    state.pkgs = await Promise.all(state.bundle.packages.map((p) => pkgState(p.path)));
    renderName();
    renderPackages();
  }

  async function connect() {
    if (state.busy) return;
    state.busy = true;
    try {
      const a = await waitForAdena();
      if (!a) throw new Error("Adena is not installed in this browser. Get it at adena.app, then reload this page.");
      const est = await a.AddEstablish("Bob deploy");
      if (!okStatus(est)) throw new Error(refused(est) ? "You declined the connection." : (est && est.message) || "Adena did not connect.");
      setAccount(await ensureNetwork(a));
      $("connect").textContent = "Reconnect";
      const bal = await balance(state.address);
      const need = estimate();
      if (bal === null) status("");
      else if (need && bal < need) status(`This account holds ${S.formatUgnot(bal)} GNOT. Sending every package not yet on chain needs about ${S.formatUgnot(need)} GNOT, mostly storage deposit. Fund it before you start.`, "bad");
      else status(`This account holds ${S.formatUgnot(bal)} GNOT.${need ? ` Sending every package not yet on chain needs about ${S.formatUgnot(need)} GNOT, mostly storage deposit.` : ""}`);
    } catch (e) {
      status(e.message, "bad");
    } finally {
      state.busy = false;
      await refresh().catch((e) => status(e.message, "bad"));
    }
  }

  // estimate is the ugnot the packages not yet on chain would take: their
  // storage deposit plus each transaction's fee. 0 when nothing is left.
  function estimate() {
    let total = 0n;
    state.bundle.packages.forEach((p, i) => {
      if (state.pkgs[i]) return;
      total += BigInt(p.bytes * DEPOSIT_PER_BYTE);
      if (state.price) total += S.fee(p.gas, state.price);
    });
    return total;
  }

  async function waitForAdena() {
    for (let i = 0; i < 20 && !window.adena; i++) await new Promise((r) => setTimeout(r, 100));
    return window.adena;
  }

  // run signs with fn, then polls landed until the chain shows the result:
  // Adena can answer before the block that holds the transaction is saved.
  async function run(label, fn, landed) {
    if (state.busy) return;
    state.busy = true;
    renderName();
    renderPackages();
    let ok = false;
    try {
      await fn();
      status(`${label} sent. Waiting for the next block…`);
      for (let i = 0; i < 30 && !(ok = await landed().catch(() => false)); i++) {
        await new Promise((r) => setTimeout(r, 2000));
      }
    } catch (e) {
      status(e.message, "bad");
      state.busy = false;
      await refresh().catch(() => {});
      return;
    }
    state.busy = false;
    await refresh();
    if (ok) status(`${label}: done.`);
    else status(`${label}: the chain does not show it after a minute. Check the transaction in Adena before sending again.`, "bad");
  }

  function register() {
    const ns = state.bundle.namespace;
    return run(`Registering ${ns}`, () => submit({
      type: "/vm.m_call",
      value: { caller: state.address, send: "", max_deposit: "", pkg_path: NAMEREG, func: "Register", args: [ns] },
    }, REGISTER_GAS), async () => (await nameOwner(ns)) !== "");
  }

  // sendPackage sends package i. resend replaces a copy already parked
  // for approval, so landing cannot be read from its state.
  async function sendPackage(i, resend) {
    const p = state.bundle.packages[i];
    const before = resend ? await parkedHeight(p.path) : 0;
    return run(resend ? `Resending ${p.path}` : p.path, () => submit({
      type: "/vm.m_addpkg",
      value: {
        creator: state.address,
        package: { name: p.name, path: p.path, files: p.files.map((f) => ({ name: f.name, body: f.body })) },
        send: "",
        max_deposit: "",
      },
    }, p.gas), async () => resend ? (await parkedHeight(p.path)) > before : (await pkgState(p.path)) !== "");
  }

  async function init() {
    const n = $("net");
    n.textContent = `${net.name} · ${chainId}`;
    n.className = net.mainnet ? "net main" : "net test";
    document.title = `Deploy Bob · ${net.name}`;
    $("main-note").hidden = !net.mainnet;
    try {
      const res = await fetch(bundleFile, { cache: "no-store" });
      if (!res.ok) throw new Error(`${bundleFile} is missing. Run scripts/build-deploy-page.sh${chainId === "gnoland-1" ? " <namespace> gnoland-1" : ""} first.`);
      state.bundle = await res.json();
      // A bundle built for one chain is never sent to another: the mainnet
      // bundle carries the token registry file and leaves out v0.
      const built = state.bundle.chain || "onyx-1";
      if (built !== chainId && !(built === "onyx-1" && chainId === "dev")) {
        throw new Error(`${bundleFile} was built for ${built}, not ${chainId}. Rebuild it with scripts/build-deploy-page.sh.`);
      }
      $("bundle-name").textContent = bundleFile;
      const ns = state.bundle.namespace;
      $("ns").textContent = ns;
      $("ns-paths").textContent = `gno.land/p/${ns}/ and gno.land/r/${ns}/`;
      try { state.price = S.parseGasPrice(JSON.parse(await abci("auth/gasprice"))); } catch { state.price = null; }
      if (!state.price) status("Could not read the chain's gas price, so fees cannot be worked out. Reload to try again.", "bad");
      $("connect").addEventListener("click", connect);
      $("register").addEventListener("click", register);
      await refresh();
    } catch (e) {
      status(e.name === "TimeoutError" ? `${net.name} did not answer. Reload to try again.` : e.message, "bad");
    }
  }

  init();
})();
