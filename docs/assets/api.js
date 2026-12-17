/* moongltf — filter the generated API schedule without touching anchors. */
(function () {
  "use strict";
  var input = document.getElementById("api-filter");
  var nav = document.getElementById("api-nav");
  var body = document.getElementById("api-body");
  var empty = document.getElementById("api-empty");
  if (!input || !nav || !body) {
    return;
  }
  function apply() {
    var query = input.value.trim().toLowerCase();
    var entries = body.querySelectorAll(".api-entry");
    var visibleByPackage = {};
    var totalVisible = 0;
    for (var i = 0; i < entries.length; i++) {
      var entry = entries[i];
      var name = (entry.getAttribute("data-name") || "").toLowerCase();
      var text = (entry.textContent || "").toLowerCase();
      var show = !query || name.indexOf(query) !== -1 || text.indexOf(query) !== -1;
      entry.classList.toggle("is-hidden", !show);
      var section = entry.closest(".api-pkg");
      var key = section ? section.getAttribute("data-pkg") : "";
      if (show) {
        if (key) {
          visibleByPackage[key] = (visibleByPackage[key] || 0) + 1;
        }
        totalVisible += 1;
      }
    }
    var sections = body.querySelectorAll(".api-pkg");
    for (var s = 0; s < sections.length; s++) {
      var skey = sections[s].getAttribute("data-pkg");
      sections[s].classList.toggle("is-hidden", !!query && !visibleByPackage[skey]);
    }
    var groups = nav.querySelectorAll(".api-group");
    for (var g = 0; g < groups.length; g++) {
      var gkey = groups[g].getAttribute("data-pkg");
      var links = groups[g].querySelectorAll(".api-list a");
      for (var l = 0; l < links.length; l++) {
        var lname = (links[l].getAttribute("data-name") || "").toLowerCase();
        links[l].classList.toggle("is-hidden", !!query && lname.indexOf(query) === -1);
      }
      groups[g].classList.toggle("is-hidden", !!query && !visibleByPackage[gkey]);
    }
    if (empty) {
      empty.hidden = !(query && totalVisible === 0);
    }
  }
  input.addEventListener("input", apply);
  apply();
})();
