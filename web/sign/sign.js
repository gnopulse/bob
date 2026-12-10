// The Bob signing page. It reads a call from the link, checks it against
// the chain, and gives it to Adena when the visitor presses Sign. All text
// from the link or the chain goes into the page as text, never as HTML.

(function () {
  "use strict";
  const S = window.BobSign;
  // GALLERY is Bob's home on chain, linked when the page is opened bare.
  const GALLERY = "https://onyx.testnets.gno.land/r/nym-bobkit001/gallery/v0";
  const $ = (id) => document.getElementById(id);
  const show = (el, on = true) => { el.hidden = !on; };

  const state = { call: null, rpc: null, price: null, verified: false, address: "", busy: false, badGas: false };

  function fail(msg) {
    $("error-text").textContent = msg;
    show($("error"));
    show($("call"), false);
    show($("done"), false);
  }

  function status(msg, kind) {
    const el = $("status");
    el.textContent = msg || "";
    el.className = "status" + (kind ? " " + kind : "");
  }

  // abci runs an ABCI query and returns the decoded data, or throws with the
  // chain's error message.
  async function abci(path, data) {
    const r = await state.rpc.abci(path, data);
    if (r.Error) {
      const log = String(r.Log || "");
      const m = /package not found[^\n]*/.exec(log);
      throw new Error(m ? m[0] : "The chain refused the query");
    }
    const bytes = Uint8Array.from(atob(r.Data || ""), (c) => c.charCodeAt(0));
    return new TextDecoder().decode(bytes);
  }

  function renderCall(c) {
    const net = c.net;
    const badge = $("net");
    badge.textContent = `${net.name} · ${c.chain}`;
    badge.className = "net " + (net.mainnet ? "main" : "test");
    show($("mainnet"), net.mainnet);

    $("func").textContent = c.func;
    const path = c.pkg.slice("gno.land".length);
    $("realm").textContent = c.pkg;
    $("realm").href = net.web + path;
    $("source").href = net.web + path + "$source";
    $("send").textContent = S.formatCoins(c.send);
    $("gas").value = String(c.gas);
    show($("call"));
  }

  function renderArgs(fields) {
    const tbody = $("args").querySelector("tbody");
    tbody.textContent = "";
    for (const f of fields) {
      const tr = document.createElement("tr");
      const name = document.createElement("td");
      name.textContent = f.name;
      if (f.linkName && f.linkName !== f.name) {
        const note = document.createElement("div");
        note.className = "muted small";
        note.textContent = `the page called it "${f.linkName}"`;
        name.appendChild(note);
      }
      const type = document.createElement("td");
      type.className = "mono small";
      type.textContent = f.type.replace(/^\.uverse\./, "");
      const val = document.createElement("td");
      const code = document.createElement("code");
      code.className = "value";
      code.textContent = f.value === "" ? "(empty)" : f.value;
      val.appendChild(code);
      if (f.warning) {
        const w = document.createElement("div");
        w.className = "warn-text small";
        w.textContent = f.warning;
        val.appendChild(w);
      }
      tr.append(name, type, val);
      tbody.appendChild(tr);
    }
    show($("args"), fields.length > 0);
    show($("noargs"), fields.length === 0);
  }

  function renderFee() {
    if (!state.price) { $("fee").textContent = "unknown"; return; }
    const f = S.fee(state.call.gas, state.price);
    $("fee").textContent = `up to ${S.formatUgnot(f)} GNOT (${state.call.gas.toLocaleString("en-US")} gas)`;
  }

  // describeTokenCall adds a plain line such as "5 BRICK from your account
  // to g1…" when the call is a standard GRC20 one on the realm's own token.
  // It only adds words: a failed lookup leaves the page as it was.
  async function describeTokenCall(fields) {
    const c = state.call;
    if (!["Transfer", "Approve", "TransferFrom"].includes(c.func)) return;
    try {
      const key = S.qevalValue(await abci("vm/qeval", S.tokenKeyQuery(c.pkg)));
      const symbol = S.tokenSymbol(c.pkg, key);
      if (!symbol) return;
      const decimals = S.qevalValue(await abci("vm/qeval", `gno.land/r/nt/grc20reg/v0.MustGet("${key}").GetDecimals()`));
      const effect = S.tokenEffect(c.func, fields, { symbol, decimals });
      if (!effect) return;
      $("effect-label").textContent = effect.label;
      $("effect").textContent = effect.text;
      show($("effect-label"));
      show($("effect"));
    } catch {
      // The registry is optional; the arguments table still shows the call.
    }
  }

  async function verify() {
    const c = state.call;
    const check = $("check");
    try {
      const [funcsRaw, priceRaw] = await Promise.all([abci("vm/qfuncs", c.pkg), abci("auth/gasprice").catch(() => "")]);
      try { state.price = S.parseGasPrice(JSON.parse(priceRaw)); } catch { state.price = null; }
      renderFee();
      const m = S.matchFunc(JSON.parse(funcsRaw), c);
      if (m.error) throw new Error(m.error);
      renderArgs(m.fields);
      describeTokenCall(m.fields);
      const warned = m.fields.some((f) => f.warning);
      check.className = "banner " + (warned ? "warn" : "good");
      check.textContent = warned
        ? `${c.func} exists on ${c.chain}, but an argument looks wrong for its type. The call will probably fail.`
        : `${c.func} exists on ${c.chain} and the arguments match its parameters.`;
      if (!state.price) {
        check.className = "banner warn";
        check.textContent = "Could not read the chain's gas price, so the fee cannot be worked out. Try again later.";
        return;
      }
      state.verified = true;
      $("connect").disabled = state.badGas;
    } catch (e) {
      check.className = "banner bad";
      check.textContent = `Could not confirm this call on ${c.chain}: ${e.message}`;
    }
  }

  function adena() { return window.adena; }

  async function waitForAdena() {
    for (let i = 0; i < 20 && !adena(); i++) await new Promise((r) => setTimeout(r, 100));
    return adena();
  }

  const okStatus = (r) => r && (r.status === "success" || r.type === "ALREADY_CONNECTED" || r.code === 0);
  const refused = (r) => /reject|cancel|denied/i.test(`${(r && r.type) || ""} ${(r && r.message) || ""}`);

  async function ensureNetwork(a) {
    const c = state.call;
    const acct = await a.GetAccount();
    if (!okStatus(acct) || !acct.data || !acct.data.address) throw new Error("Adena is locked. Unlock it and try again.");
    if (acct.data.chainId === c.chain) return acct.data.address;
    status(`Asking Adena to switch to ${c.net.name}…`);
    let sw = await a.SwitchNetwork(c.chain);
    if (!okStatus(sw) && sw && sw.type === "UNADDED_NETWORK") {
      status(`Asking Adena to add ${c.net.name}…`);
      const add = await a.AddNetwork({ chainId: c.chain, chainName: c.net.name, rpcUrl: await state.rpc.url() });
      if (!okStatus(add)) throw new Error(refused(add) ? "You declined adding the network." : (add && add.message) || "Adena could not add the network.");
      sw = await a.SwitchNetwork(c.chain);
    }
    if (!okStatus(sw)) throw new Error(refused(sw) ? "You declined switching networks." : (sw && sw.message) || "Adena could not switch networks.");
    const again = await a.GetAccount();
    if (!okStatus(again) || again.data.chainId !== c.chain) throw new Error(`Adena is not on ${c.chain}.`);
    return again.data.address;
  }

  // sequence is the account's transaction count, or -1 when unknown.
  async function sequence(address) {
    try {
      const acct = JSON.parse(await abci(`auth/accounts/${address}`));
      return Number((acct && acct.BaseAccount && acct.BaseAccount.sequence) || 0);
    } catch {
      return -1;
    }
  }

  // watchSequence resolves once the account's sequence passes start. Adena
  // does not always answer DoContract (seen on a local chain), and the chain
  // is the record of whether the visitor's transaction went out.
  function watchSequence(address, start, stop) {
    return new Promise((resolve) => {
      const tick = async () => {
        if (stop.done) return;
        const now = await sequence(address);
        if (start >= 0 && now > start) resolve();
        else setTimeout(tick, 2000);
      };
      setTimeout(tick, 2000);
    });
  }

  async function balanceWarning(address) {
    try {
      const raw = await abci(`bank/balances/${address}`);
      const coins = JSON.parse(raw);
      const have = S.ugnotIn(String(coins).replace(/"/g, ""));
      const need = S.ugnotIn(state.call.send) + S.fee(state.call.gas, state.price);
      if (have < need) return `This account holds ${S.formatUgnot(have)} GNOT, less than the ${S.formatUgnot(need)} GNOT the call can cost.`;
    } catch { /* the balance is a courtesy check; Adena shows the real one */ }
    return "";
  }

  async function connect() {
    if (state.busy || !state.verified || state.badGas) return;
    state.busy = true;
    status("");
    try {
      const a = await waitForAdena();
      if (!a) {
        status("Adena is not installed in this browser. Get it at adena.app, then reload this page.", "bad");
        return;
      }
      const est = await a.AddEstablish("Bob signer");
      if (!okStatus(est)) throw new Error(refused(est) ? "You declined the connection." : (est && est.message) || "Adena did not connect.");
      setAccount(await ensureNetwork(a));
      show($("connect"), false);
      show($("sign"));
      $("sign").disabled = state.badGas;
      const warn = await balanceWarning(state.address);
      status(warn, warn ? "warn" : "");
    } catch (e) {
      status(e.message, "bad");
    } finally {
      state.busy = false;
    }
  }

  function setAccount(address) {
    state.address = address;
    const acct = $("account");
    acct.textContent = `Signing as ${address}`;
    show(acct);
  }

  async function sign() {
    if (state.busy || !state.verified || !state.address || state.badGas) return;
    state.busy = true;
    $("sign").disabled = true;
    const c = state.call;
    const stop = { done: false };
    try {
      const a = adena();
      // The account or network may have changed since connecting.
      const address = await ensureNetwork(a);
      if (address !== state.address) {
        // Show the new account and stop: the visitor reviews it, then a
        // second press signs with it.
        setAccount(address);
        const warn = await balanceWarning(address);
        status(`Adena switched to another account. Check it above${warn ? ` (${warn})` : ""}, then press Sign again.`, "warn");
        $("sign").disabled = false;
        return;
      }
      status("Waiting for you to confirm in Adena…");
      const start = await sequence(address);
      const seen = watchSequence(address, start, stop).then(() => "seen");
      const reply = a.DoContract({
        messages: [{
          type: "/vm.m_call",
          value: { caller: address, send: c.send, max_deposit: "", pkg_path: c.pkg, func: c.func, args: c.args.map((x) => x.value) },
        }],
        gasFee: Number(S.fee(c.gas, state.price)),
        gasWanted: c.gas,
        memo: "",
      });
      const res = await Promise.race([reply, seen]);
      if (res === "seen") {
        sentUnconfirmed();
        return;
      }
      if (!res || res.status !== "success") {
        throw new Error(refused(res) ? "You declined the transaction. Nothing was sent." : (res && res.message) || "The transaction failed.");
      }
      const d = res.data || {};
      done(d.hash || d.txHash || "", d.height || "");
    } catch (e) {
      status(e.message, "bad");
      $("sign").disabled = false;
    } finally {
      stop.done = true;
      state.busy = false;
    }
  }

  function done(hash, height) {
    const c = state.call;
    show($("call"), false);
    $("hash").textContent = hash ? `Transaction ${hash}` : "";
    $("height").textContent = height ? String(height) : "the next block";
    $("back").href = c.net.web + c.pkg.slice("gno.land".length);
    if (c.chain === "gnoland-1" && hash) {
      $("explorer").href = "https://gnoscan.io/transactions/details?txhash=" + encodeURIComponent(hash);
      show($("explorer"));
    }
    show($("done"));
  }

  // sentUnconfirmed is shown when the account sent a transaction but Adena
  // gave no result. The chain charges fees for failed calls too, so this
  // does not claim success.
  function sentUnconfirmed() {
    done("", "");
    $("done-title").textContent = "Transaction sent";
    $("done-text").textContent = "Your account sent a transaction, but Adena did not report the result. Open the realm page to see whether it worked.";
  }

  function editGas() {
    const row = $("gas-row");
    show(row, row.hidden);
    if (!row.hidden) $("gas").focus();
  }

  // setGas applies an edited gas limit. While the field holds no valid
  // number, Connect and Sign are off: the page never signs with a value
  // other than the one shown.
  function setGas() {
    const raw = $("gas").value.trim();
    const v = Number(raw);
    const ok = /^[0-9]+$/.test(raw) && v >= 1 && v <= S.LIMITS.gasMax;
    state.badGas = !ok;
    $("gas").classList.toggle("invalid", !ok);
    $("gas").setAttribute("aria-invalid", String(!ok));
    $("gas-error").textContent = ok ? "" : `Enter a whole number from 1 to ${S.LIMITS.gasMax.toLocaleString("en-US")}.`;
    if (ok) {
      state.call.gas = v;
      renderFee();
    }
    $("connect").disabled = !ok || !state.verified;
    $("sign").disabled = !ok || !state.address;
  }

  function init() {
    show($("app"));
    // Refuse to run inside another site's frame, where buttons could be
    // dressed up as something else.
    if (window.top !== window.self) {
      fail("This page cannot be shown inside another page. Open the link directly.");
      return;
    }
    if (!window.location.search) {
      // Opened directly, not from a sign button.
      if (window.location.hostname === "127.0.0.1") {
        $("demo-link").href = S.NETWORKS.dev.web + "/r/bob/bricks/v0";
        $("demo-link").textContent = "Open the local BRICK demo";
      } else {
        $("demo-link").href = GALLERY;
      }
      show($("empty"));
      return;
    }
    const parsed = S.parse(window.location.search);
    if (parsed.error) { fail(parsed.error); return; }
    state.call = parsed.call;
    state.rpc = S.rpcClient(parsed.call.net);
    document.title = `Sign ${parsed.call.func} · Bob`;
    renderCall(parsed.call);
    $("connect").addEventListener("click", connect);
    $("sign").addEventListener("click", sign);
    $("edit-gas").addEventListener("click", editGas);
    $("gas").addEventListener("input", setGas);
    verify();
  }

  init();
})();
