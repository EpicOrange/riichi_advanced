// If you want to use Phoenix channels, run `mix help phx.gen.channel`
// to get started and then uncomment the line below.
// import "./user_socket.js"

// You can include dependencies in two ways.
//
// The simplest option is to put them in assets/vendor and
// import them using relative paths:
//
//     import "../vendor/some-package.js"
//
// Alternatively, you can `npm install some-package --prefix assets` and import
// them using a path starting with the package name:
//
//     import "some-package"
//

let Hooks = {};

// sortable.js
window.dragging = false;
import Sortable from "sortablejs";
Hooks.SortableHand = {
  mounted() {
    new Sortable(this.el, {
      animation: 150,
      delay: 50,
      filter: ".call, .removed",
      dragClass: "drag-item",
      ghostClass: "drag-ghost",
      fallbackClass: "drag-fallback",
      forceFallback: true,
      sort: true,
      onStart: e => {
        window.dragging = true;
        window.mouseDownElement = null;
        if (window.selectedTile !== null) window.selectedTile.removeAttribute("selected");
        this.el.parentElement.setAttribute("no-anim", "");
        window.selectedTile = null;
      },
      onEnd: e => {
        const index = +e.item.attributes.getNamedItem("data-id").value; // of dragged item
        const {clientX, clientY} = e.originalEvent.changedTouches?.[0] || e.originalEvent;
        // just check final cursor position to see if it's in the sortable element
        const elems = document.elementsFromPoint(clientX, clientY);
        if (elems.includes(this.el)) {
          let params = {old: index, new: e.newDraggableIndex, ...e.item.dataset};
          this.pushEventTo(this.el, "reposition", params);
        } else {
          e.item.removeAttribute("selected");
          e.item.setAttribute("played", "");
          this.pushEvent("play_tile", {index}, playTileCallback(e.item));
          window.selectedTile = null;
        }
        window.dragging = false;
      },
    });
  }
};

function getHoveredTileElement(elem) {
  if (!elem) return null;
  const isTile = elem.classList.contains("tile");
  const isPianoKey = elem.classList.contains("hand-piano-key");
  const isCall = elem.classList.contains("call");
  if ((isTile || isCall) && elem.attributes.hasOwnProperty("data-id")) {
    return elem;
  } else if (isPianoKey) {
    const hand = document.getElementById("hand self tiles");
    const ix = [...elem.parentElement.children].indexOf(elem);
    return [...hand.children].filter(e => !e.classList.contains("removed"))[ix] || null;
  } else {
    return getHoverTarget(elem.parentElement);
  }
}
window.selectedTile = null;
const playTileCallback = playedTile => () => {
  playedTile.removeAttribute("played");
  window.dispatchEvent(new CustomEvent("phx:clear-waits", {}));
}
Hooks.Hand = {
  mounted() {
    // play and discard tiles
    this.el.addEventListener("mouseup", e => {
      if (window.dragging) return;
      let target = getHoveredTileElement(e.target);
      if (target === null) return;
      if (!target.parentElement.id.includes("self")) return; // can only play our own tiles
      if (target.classList.contains("markable") || target.classList.contains("marked")) return; // mark instead
      window.ignoreDoubleClick = true;
      if (window.selectedTile !== target || !target.hasAttribute("selected")) {
        if (window.selectedTile !== null) window.selectedTile.removeAttribute("selected");
        target.setAttribute("selected", "");
        window.selectedTile = target;
      } else if (target.parentElement.parentElement.classList.contains("your-turn") && target.hasAttribute("selected")) {
        target.removeAttribute("selected");
        this.el.removeAttribute("no-anim");
        target.setAttribute("played", "");
        window.selectedTile = null;
        this.pushEvent("play_tile", {index: +target.attributes.getNamedItem("data-id").value}, playTileCallback(target));
      }
    });
    window.addEventListener("phx:clear-selection", e => {
      if (!this.el.id.includes("self")) return;
      const tiles = this.el.querySelector(".tiles");
      for (const tile of tiles.children) tile.removeAttribute("selected");
      window.selectedTile = null;
    });
    window.addEventListener("phx:new-round", e => {
      this.el.removeAttribute("no-anim");
      window.dispatchEvent(new CustomEvent("phx:clear-waits"));
      window.dispatchEvent(new CustomEvent("phx:clear-selection"));
    });
    window.addEventListener("phx:round-end", e => {
      this.el.setAttribute("no-anim", "");
    });

    // hover logic
    this.el.addEventListener("mouseenter", e => {
      if (window.dragging) return;
      let target = getHoveredTileElement(e.target);
      if (target === null) return;
      const showWaits = document.getElementById("show-waits");
      if (showWaits === null) return;
      const seat = this.el.attributes.getNamedItem("data-seat").value;
      const ix = +target.attributes.getNamedItem("data-id").value;
      const yourTurn = target.parentElement.parentElement.classList.contains("your-turn");
      const yourHand = target.parentElement.classList.contains("self");
      showWaits.dispatchEvent(new CustomEvent("ra:render-waits", {detail: {seat, ix, yourTurn, yourHand}}));
    }, true);
    this.el.addEventListener("mouseleave", e => {
      const showWaits = document.getElementById("show-waits");
      if (showWaits === null) return;
      showWaits.dispatchEvent(new CustomEvent("ra:render-waits"));
    }, true);
  }
};

Hooks.ShowWaits = {
  mounted() {
    this.currentKey = null;
    this.waitsByKey = {}; // null if not tenpai
    this.el.addEventListener("ra:render-waits", e => {
      this.el.replaceChildren();
      if (this.waitsByKey === null || e.detail === null) {
        // just hide waits
        // console.log("hiding waits");
      } else {
        const byTile = e.detail.yourHand && e.detail.yourTurn;
        const key = this.currentKey = byTile ? e.detail.ix : e.detail.seat;
        if (this.waitsByKey[e.detail.seat] === null) {
          // console.log(`case 0: ${e.detail.seat} is not visible and tenpai`);
          return;
        }
        switch (this.waitsByKey[key]) {
          case undefined:
            // console.log(`case 1: waits have not been retrieved yet for key ${key}`);
            this.el.appendChild(document.importNode(document.getElementById("visible-waits-loading").content, true));
            // retrieve waits
            this.waitsByKey[key] = "loading";
            this.seat = e.detail.seat;
            this.pushEvent("retrieve_waits", {...e.detail, ix: key});
            break;
          case "loading":
            // console.log(`case 2: key ${key} is pending`);
            this.el.appendChild(document.importNode(document.getElementById("visible-waits-loading").content, true));
            break;
          case null:
            // console.log(`case 3: key ${key} is not a wait`);
            this.waitsByKey[e.detail.seat] = null;
            break;
          default:
            const waits = this.waitsByKey[key];
            // console.log(`case 4: displaying ${waits.length} waits for key ${key}`);
            let total = 0;
            for (const {tile, num, label} of waits) {
              const waitElement = document.createElement("div");
              waitElement.className = "visible-wait";
              const numElement = document.createElement("div");
              numElement.textContent = num;
              numElement.className = "visible-wait-num";
              waitElement.appendChild(numElement);
              if (label) {
                const labelElement = document.createElement("div");
                labelElement.textContent = label;
                labelElement.className = "visible-wait-label";
                waitElement.appendChild(labelElement);
              }
              const tileElement = document.createElement("div");
              tileElement.className = tile;
              if (num === 0) tileElement.classList.add("inactive");
              waitElement.appendChild(tileElement);
              total += num;
              this.el.appendChild(waitElement);
            }
            if (total > 0) {
              const totalElem = document.createElement("div");
              totalElem.textContent = ` = ${total}`;
              this.el.appendChild(totalElem);
            }
        }
      }
    });
    window.addEventListener("phx:save-waits", e => {
      const {ixs, waits, seat, turn} = e.detail;
      const yourTurn = seat === turn;
      const showWaits = document.getElementById("show-waits");
      if (showWaits === null) return;
      if (ixs !== null) {
        for (const ix of ixs) this.waitsByKey[ix] = waits;
      } else {
        this.waitsByKey[seat] = waits;
      }
      if (waits === null) {
        showWaits.dispatchEvent(new CustomEvent("ra:render-waits"));
      } else {
        showWaits.dispatchEvent(new CustomEvent("ra:render-waits", {detail: {...e.detail, yourTurn, ix: this.currentKey}}));
      }
    });
    window.addEventListener("phx:clear-waits", e => {
      const seats = e.detail.seats;
      if (this.waitsByKey === null) {
        this.waitsByKey = {};
      } else {
        const newWaitsByKey = {};
        for (const dir of ["east", "south", "west", "north"]) {
          if (!seats.includes(dir)) newWaitsByKey[dir] = this.waitsByKey[dir];
        }
        this.waitsByKey = newWaitsByKey;
      }
      if (seats.includes(this.currentKey)) {
        const showWaits = document.getElementById("show-waits");
        if (showWaits !== null) showWaits.dispatchEvent(new CustomEvent("ra:render-waits"));
      }
    });
  }
};

Hooks.LedgerHover = {
  mounted() {
    const key = this.el.dataset.key;
    console.log(this.el.dataset, key);
    this.el.addEventListener("mouseenter", e => { document.getElementById("score-ledger-container").classList.add(key); });
    this.el.addEventListener("mouseleave", e => { document.getElementById("score-ledger-container").classList.remove(key); });
  }
};

function getCancellableClickTarget(elem) {
  if (!elem) return null;
  if (elem.attributes.hasOwnProperty("phx-cancellable-click")) return elem;
  return getCancellableClickTarget(elem.parentElement);
}
function getHoverTarget(elem) {
  if (!elem) return null;
  if (elem.attributes.hasOwnProperty("phx-hover")) return elem;
  return getHoverTarget(elem.parentElement);
}
function isButtonElement(elem) {
  if (!elem) return false;
  if (elem.tagName == "LABEL" || elem.tagName == "BUTTON") return true;
  const attrs = elem.attributes;
  if (attrs.hasOwnProperty("phx-click") || attrs.hasOwnProperty("phx-cancellable-click")) return true;
  return isButtonElement(elem.parentElement);
}

window.mouseDownElement = null;
window.hoverElement = null;
window.ignoreDoubleClick = false;
function doDoubleOrRightClick(e, eventName) {
  if (isButtonElement(e.target)) return;
  const firstDraw = document.querySelector("[id=\"hand self tiles\"] > div.tile.draw");
  const tileClicked = e.target.classList.contains("tile") || e.target.classList.contains("tiles");
  if (firstDraw !== null && !firstDraw.hasAttribute("played") && !tileClicked) {
    firstDraw.setAttribute("played", "");
    window.selectedTile = null;
    this.pushEvent(eventName, {"tag_name": e.target.tagName, "classes": [...e.target.classList, ...e.target.parentElement.classList]}, playTileCallback(firstDraw));
  } else if (!tileClicked && !e.target.parentElement.classList.contains("self")) {
    const button = document.querySelector("div.buttons > button[phx-value-name=\"skip\"]");
    if (button !== null) {
      document.querySelector("div.buttons").setAttribute("pressed", "");
      this.pushEvent(eventName, {"tag_name": e.target.tagName, "classes": [...e.target.classList, ...e.target.parentElement.classList]});
      window.dispatchEvent(new CustomEvent("phx:clear-selection", {}));
    }
  }
}
function addCancellableClickListeners() {
  this.el.addEventListener("mousedown", e => {
    var target = getCancellableClickTarget(e.target);
    if (target !== null && !target.disabled) {
      window.mouseDownElement = target;
    }
    // prevent double click if the first click was on a button
    window.ignoreDoubleClick = isButtonElement(e.target);
  });
  this.el.addEventListener("mouseup", e => {
    var target = getCancellableClickTarget(e.target);
    if (target !== null && !target.disabled) {
      if (window.mouseDownElement == target) {
        var params = {};
        for (let attr of target.attributes) {
          if (attr.name.startsWith("phx-value-")) {
            var key = attr.name.substring(10);
            params[key] = attr.value;
          }
        }
        if (target.attributes.hasOwnProperty("phx-target")) {
          this.pushEventTo(target.getAttribute("phx-target"), target.getAttribute("phx-cancellable-click"), params);
        } else {
          this.pushEvent(target.getAttribute("phx-cancellable-click"), params);
        }
      }
      window.mouseDownElement = null;
      if (isButtonElement(e.target)) {
        // if a button was clicked, unset ignoreDoubleClick and unselect tile
        window.ignoreDoubleClick = false;
        window.dispatchEvent(new CustomEvent("phx:clear-selection", {}));
        if (target.parentElement.hasAttribute("data-waiting")) {
          target.parentElement.setAttribute("pressed", "");
          // undo the pressed attribute in 3 seconds if necessary
          window.setTimeout(() => {e.parentElement.removeAttribute("pressed");}, 3000)
        }
      }
    }
  });
  this.el.addEventListener("dblclick", e => {
    e.preventDefault();
    if (!window.ignoreDoubleClick) {
      doDoubleOrRightClick.bind(this)(e, "double_clicked");
    }
  });
  this.el.addEventListener("contextmenu", e => {
    e.preventDefault();
    doDoubleOrRightClick.bind(this)(e, "right_clicked");
  });
  this.el.addEventListener("mousemove", e => {
    const old_target = window.hoverElement;
    const target = getHoverTarget(e.target);
    const target_changed = old_target !== target;
    if (target_changed && old_target !== null && old_target.attributes.hasOwnProperty("phx-hover-off")) {
      let params = {};
      for (let attr of old_target.attributes) {
        if (attr.name.startsWith("phx-value-")) {
          let key = attr.name.substring(10);
          params[key] = attr.value;
        }
      }
      if (old_target.attributes.hasOwnProperty("phx-target")) {
        this.pushEventTo(old_target.getAttribute("phx-target"), old_target.getAttribute("phx-hover-off"), params);
      } else {
        this.pushEvent(old_target.getAttribute("phx-hover-off"), params);
      }
      window.hoverElement = null;
    }
    if (target !== null && target_changed) {
      let params = {};
      for (let attr of target.attributes) {
        if (attr.name.startsWith("phx-value-")) {
          let key = attr.name.substring(10);
          params[key] = attr.value;
        }
      }
      if (target.attributes.hasOwnProperty("phx-target")) {
        this.pushEventTo(target.getAttribute("phx-target"), target.getAttribute("phx-hover"), params);
      } else {
        this.pushEvent(target.getAttribute("phx-hover"), params);
      }
      window.hoverElement = target;
    }
  });
};
Hooks.ClickListener = {
  mounted() {
    addCancellableClickListeners.bind(this)();
  },
  // sync dora animations
  // TODO rename ClickListener, since it does more than listen
  updated() {
    document.querySelectorAll("div.tile.dora").forEach(tile => {
      for (const anim of tile.getAnimations({subtree: true}))
        if (anim && anim.animationName.startsWith("dora"))
          anim.startTime = 0;
    });
  }
};


import Delta from "quill-delta";
import { v4 as uuidv4 } from "uuid";
window.client_doc = new Delta().insert("");
window.client_deltas = [];
window.client_delta_uuids = [];
window.server_doc = new Delta().insert("");
window.server_version = -1;
window.textarea_initialized = false;
window.safe_diff = async (from, to) => {
  return new Promise((resolve, reject) => {
    const worker = new Worker("/assets/js/safe_diff_worker.js");
    const timeout = setTimeout(() => {
      worker.terminate();
      resolve(to.concat(from.diff(new Delta())));
    }, 500);
    worker.onmessage = (e) => {
      clearTimeout(timeout);
      worker.terminate();
      resolve(new Delta(e.data.result));
    };
    worker.onerror = (e) => {
      clearTimeout(timeout);
      worker.terminate();
      console.error(e);
      // delete and reinsert everything
      resolve(to.concat(from.diff(new Delta())));
    };
    worker.postMessage({ from, to });
  });
};
Hooks.CollaborativeTextarea = {
  mounted() {
    this.el.value = "";
    var debounced = (fun) => (...args) => {
      window.clearTimeout(window.delta_debounce);
      window.delta_debounce = window.setTimeout(() => fun.apply(this, args), 50);
    };
    async function update(no_poll) {
      var old_client_doc = window.client_doc;
      var new_client_doc = new Delta().insert(this.el.value);
      var client_delta = await safe_diff(window.client_doc, new_client_doc);
      if (get_contents(window.client_doc) != get_contents(old_client_doc)) {
        // console.log("updated while we were calculating the diff");
        return;
      }
      // console.log("sending", JSON.stringify(window.client_doc), "=>", JSON.stringify(new_client_doc), "=", JSON.stringify(client_delta));
      window.client_doc = new_client_doc;
      var uuid = uuidv4();
      if (client_delta.ops.length > 0) {
        window.client_deltas.push(client_delta);
        window.client_delta_uuids.push(uuid);
        var params = {"version": window.server_version, "uuids": window.client_delta_uuids, "deltas": window.client_deltas.map(delta => delta["ops"])};
        this.pushEventTo(this.el.getAttribute("phx-target"), "push_delta", params);
      } else {
        if (!no_poll) this.pushEventTo(this.el.getAttribute("phx-target"), "poll_deltas", {"version": window.server_version});
      }
    }
    this.el.addEventListener("focus", () => debounced(update).bind(this)(false));
    this.el.addEventListener("blur", () => debounced(update).bind(this)(false));
    this.el.addEventListener("keyup", (e) => {
      debounced(update).bind(this)(false);
    });

    function get_contents(delta) {
      if (delta.ops.length > 0) return delta.ops[0]["insert"] || "";
      else return "";
    }

    async function write({from_version, version, uuids, deltas}) {
      var same_version = window.server_version == from_version;
      var initial_contents = this.el.value;
      // console.log(`Received update ${from_version}=>${version}: ${JSON.stringify(server_deltas)}`);
      
      // check if it's a full reload
      var full_reload = from_version < 0;
      if (full_reload) {
        same_version = true;
        window.server_doc = new Delta().insert("");
        window.server_version = from_version;
        // console.log("initialized", JSON.stringify(uuids), JSON.stringify(deltas));
      }

      var server_deltas = deltas.map(delta => new Delta(delta));
      var server_delta = server_deltas.reduce((acc, delta) => acc.compose(delta), new Delta());
      if (same_version) { // TODO just drop initial deltas if we're a newer version
        if (window.textarea_initialized) {
          await update.bind(this)(true); // add current delta, if there is one, to window.client_deltas
        }
        // take only client deltas that are not accounted for by the server delta
        var flattened_uuids = uuids.flat();
        var client_delta_uuids = window.client_delta_uuids.filter(uuid => !flattened_uuids.includes(uuid));
        var client_deltas = window.client_deltas.filter((delta, i) => !flattened_uuids.includes(window.client_delta_uuids[i]));
        var client_delta = client_deltas.reduce((acc, delta) => acc.compose(delta), new Delta());
        // store diff between client and server doc (for cursor calculation later)
        var undo = await safe_diff(window.client_doc, window.server_doc);
        var redo = undo.invert(window.client_doc);

        if (this.el.value != initial_contents) {
          // console.log("updated while we were calculating diffs");
          return;
        }

        // only then do we register this update to the server doc
        window.server_version = version;
        window.server_doc = window.server_doc.compose(server_delta);
        // set textarea to client doc contents
        window.client_doc = window.server_doc.compose(client_delta);
        // console.log("writing", initial_contents, "=>", get_contents(window.client_doc));
        this.el.value = get_contents(window.client_doc);
        // calculate new cursor position
        var server_only_deltas = server_deltas.filter((delta, i) => uuids[i].every(uuid => !window.client_delta_uuids.includes(uuid)));
        var server_only_delta = server_only_deltas.reduce((acc, delta) => acc.compose(delta), new Delta());
        this.el.selectionStart = undo.compose(server_only_delta).compose(redo).transformPosition(this.el.selectionStart);
        this.el.selectionEnd = undo.compose(server_only_delta).compose(redo).transformPosition(this.el.selectionEnd);
        // update client deltas to be all unaccounted-for client deltas
        window.client_deltas = client_deltas;
        window.client_delta_uuids = client_delta_uuids;
      } else {
        // console.log(`Rejecting update ${from_version}=>${version} since our version is ${window.server_version}`);
      }
      // finally mark textarea as initialized if we started from a full reload
      if (full_reload) {
        window.textarea_initialized = true;
      }
    }
    this.handleEvent("apply-delta", debounced(write).bind(this));
    this.handleEvent("left-page", () => {
      // leaving room page, reset js state
      console.log("left page");
      window.textarea_initialized = false;
    });
  }
};

window.addEventListener("phx:play-sound", e => {
  const audio = new Audio(e.detail.path);
  audio.play();
});
window.addEventListener("phx:copy-log", e => {
  navigator.clipboard.writeText(e.detail.log);
});

function retrieveModStore(key) {
  let mods = {};
  try {
    mods = JSON.parse(localStorage.getItem(`ra_mods_${key}`));
    if (mods === null) mods = {};
  } catch (e) { mods = {}; }
  return mods;
}
window.addEventListener("phx:save-mods", e => {
  const modStore = retrieveModStore(e.detail.key);
  modStore[e.detail.ruleset] = e.detail.mods;
  localStorage.setItem(`ra_mods_${e.detail.key}`, JSON.stringify(modStore));
});
Hooks.SaveModsButton = {
  mounted() {
    let restoreTimeoutId;
    let origText = this.el.textContent;
    this.el.addEventListener("click", () => {
      clearTimeout(restoreTimeoutId);
      this.el.disabled = true;
      this.el.textContent = this.el.dataset.savingText;
      this.pushEvent("save_mods", {}, ({key, ruleset, mods}) => {
        const modStore = retrieveModStore(key);
        modStore[ruleset] = mods;
        localStorage.setItem(`ra_mods_${key}`, JSON.stringify(modStore));
        this.el.disabled = false;
        this.el.textContent = this.el.dataset.savedText;
        restoreTimeoutId = window.setTimeout(() => {this.el.textContent = origText;}, 1000);
      });
    });
  }
};
Hooks.LoadModsButton = {
  mounted() {
    let restoreTimeoutId;
    let origText = this.el.textContent;
    const loadMods = (key => {
      clearTimeout(restoreTimeoutId);
      this.el.disabled = true;
      this.el.textContent = this.el.dataset.loadingText;
      const modStore = retrieveModStore(key);
      const mods = modStore[this.el.dataset.ruleset];
      if (mods) {
        this.pushEvent("import_mods", {mods: JSON.stringify(mods)});
        this.el.disabled = false;
        this.el.textContent = this.el.dataset.loadedText;
        restoreTimeoutId = window.setTimeout(() => {this.el.textContent = origText;}, 1000);
      } else {
        this.el.textContent = origText;
      }
    }).bind(this);
    this.el.addEventListener("click", () => { loadMods("manual"); });
    window.addEventListener("phx:load-mods", () => { loadMods("auto"); });
    loadMods("auto"); // load last mods on mount
  }
};

window.addEventListener("phx:export-mods", e => {
  navigator.clipboard.writeText(JSON.stringify(e.detail.mods));
});
Hooks.ExportModsButton = {
  mounted() {
    let restoreTimeoutId;
    let origText = this.el.textContent;
    this.el.addEventListener("click", () => {
      clearTimeout(restoreTimeoutId);
      this.el.disabled = true;
      this.el.textContent = this.el.dataset.savingText;
      this.pushEvent("save_mods", {}, ({mods}) => {
        navigator.clipboard.writeText(JSON.stringify(mods));
        this.el.disabled = false;
        this.el.textContent = this.el.dataset.savedText;
        restoreTimeoutId = window.setTimeout(() => {this.el.textContent = origText;}, 1000);
      })
    });
  }
};
Hooks.ImportModsButton = {
  mounted() {
    let restoreTimeoutId;
    let origText = this.el.textContent;
    this.el.addEventListener("click", async e => {
      clearTimeout(restoreTimeoutId);
      this.el.disabled = true;
      this.el.textContent = this.el.dataset.loadingText;
      const mods = await navigator.clipboard.readText();
      if (mods) {
        this.pushEvent("import_mods", {mods: mods});
        this.el.disabled = false;
        this.el.textContent = this.el.dataset.loadedText;
        restoreTimeoutId = window.setTimeout(() => {this.el.textContent = origText;}, 1000);
      } else {
        this.el.textContent = origText;
      }
    });
  }
};

Hooks.TipsComponent = {
  mounted() {
    this.tips = [...this.el.children];
    this.numberElem = this.tips.shift();
    this.ix = Math.floor(this.tips.length * Math.random());
    this.tips[this.ix].classList.remove("hidden");
    this.numberElem.textContent = this.ix;
    this.el.addEventListener("click", () => {
      this.tips[this.ix].classList.add("hidden");
      this.ix += 1;
      if (this.ix >= this.tips.length) this.ix = 0;
      this.numberElem.textContent = this.ix + 1;
      this.tips[this.ix].classList.remove("hidden");
    });
    this.el.addEventListener("contextmenu", () => {
      this.tips[this.ix].classList.add("hidden");
      this.ix -= 1;
      if (this.ix < 0) this.ix = this.tips.length - 1;
      this.numberElem.textContent = this.ix + 1;
      this.tips[this.ix].classList.remove("hidden");
    });
  }
};

Hooks.RoomCodeComponent = {
  mounted() {
    this.display = [...this.el.querySelector(".room-code-display").children];
    this.roomCode = [];
    this.roomCodeInput = this.el.querySelector("input[name=\"room-code\"]");
    for (const button of this.el.querySelector(".room-code-buttons").children) {
      button.addEventListener("click", () => {
        if (!button.dataset.tile) {
          if (this.roomCode.length <= 0) return;
          const tile = this.roomCode.pop();
          this.display[this.roomCode.length].classList.replace(tile, "1x");
        } else if (this.roomCode.length < 3) {
          const tile = button.dataset.tile;
          this.display[this.roomCode.length].classList.replace("1x", tile);
          this.roomCode.push(tile);
        }
        this.roomCodeInput.value = this.roomCode.join(",");
      });
    }
  }
};

Hooks.RAClientSettings = {
  mounted() {
    this.pushEvent("load_client_settings", localStorage.getItem("ra_client_settings_v1"));
  }
};
window.addEventListener("phx:save-client-settings", e => {
  localStorage.setItem("ra_client_settings_v1", JSON.stringify(e.detail))
});
window.addEventListener("phx:set-style", e => {
  let css = e.detail.css.trim();
  if (css != "") document.getElementById("custom-style-head").innerHTML += css;
});

Hooks.CopyRoomLinkButton = {
  mounted() {
    let restoreTimeoutId;
    let origText = this.el.textContent;
    this.el.addEventListener("click", () => {
      clearTimeout(restoreTimeoutId);
      this.el.disabled = true;
      this.el.textContent = this.el.dataset.copiedText;
      navigator.clipboard.writeText(this.el.dataset.url);
      restoreTimeoutId = window.setTimeout(() => {
        this.el.disabled = false;
        this.el.textContent = origText;
      }, 1000);
    });
  }
};

Hooks.LoadHand = {
  mounted() {
    this.pushEvent("load_hand", localStorage.getItem("ra_scorer_hand") || "");
  }
};
window.addEventListener("phx:save-hand", e => {
  // console.log(e.detail.hand_str);
  localStorage.setItem("ra_scorer_hand", e.detail.hand_str);
});

// Include phoenix_html to handle method=PUT/DELETE in forms and buttons.
import "phoenix_html"
// Establish Phoenix Socket and LiveView configuration.
import {Socket} from "phoenix"
import {LiveSocket} from "phoenix_live_view"

let csrfToken = document.querySelector("meta[name='csrf-token']").getAttribute("content")
let liveSocket = new LiveSocket("/live", Socket, {
  // longPollFallbackMs: 2500,
  params: {_csrf_token: csrfToken},
  hooks: Hooks
});

// connect if there are any LiveViews on the page
liveSocket.connect();

// expose liveSocket on window for web console debug logs and latency simulation:
// >> liveSocket.enableDebug()
// >> liveSocket.enableLatencySim(1000)  // enabled for duration of browser session
// >> liveSocket.disableLatencySim()
// window.liveSocket = liveSocket

// liveSocket.enableLatencySim(200)
// liveSocket.disableLatencySim()
