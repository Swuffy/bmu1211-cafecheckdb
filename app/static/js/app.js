/* CafeCheckDB web interface - small progressive enhancements (no dependencies) */
(function () {
  "use strict";

  // ---- "Open a new check" dialog on the table status page
  var dialog = document.getElementById("open-dialog");
  if (dialog) {
    var form = document.getElementById("open-form");
    var title = document.getElementById("open-title");
    var sub = document.getElementById("open-sub");

    document.querySelectorAll(".table-card.empty").forEach(function (card) {
      card.addEventListener("click", function () {
        var id = card.getAttribute("data-table-id");
        var num = card.getAttribute("data-table-number");
        var cap = card.getAttribute("data-capacity");
        var loc = card.getAttribute("data-location");
        form.action = "/tables/" + id + "/open";
        title.textContent = "Open a check on Table " + num;
        sub.textContent = loc + " · seats " + cap + " · the table is currently Empty";
        var guests = form.querySelector("input[name=guest_count]");
        if (guests) guests.value = 2;
        if (typeof dialog.showModal === "function") {
          dialog.showModal();
        } else {
          dialog.setAttribute("open", "");
        }
      });
    });

    dialog.querySelectorAll("[data-close]").forEach(function (btn) {
      btn.addEventListener("click", function () { dialog.close(); });
    });

    dialog.addEventListener("click", function (e) {
      if (e.target === dialog) dialog.close();
    });
  }

  // ---- Product filter and Enter shortcut in the add-item panel
  var filter = document.getElementById("product-filter");
  var select = document.getElementById("product-select");
  if (filter && select) {
    filter.addEventListener("input", function () {
      var q = filter.value.trim().toLowerCase();
      select.querySelectorAll("option").forEach(function (opt) {
        opt.hidden = q !== "" && opt.textContent.toLowerCase().indexOf(q) === -1;
      });
      // if the selected option was filtered out, clear the selection
      if (select.selectedIndex >= 0 && select.options[select.selectedIndex].hidden) {
        select.selectedIndex = -1;
      }
    });

    select.addEventListener("keydown", function (e) {
      if (e.key === "Enter") {
        e.preventDefault();
        var qty = document.getElementById("qty-input");
        if (qty) { qty.focus(); qty.select(); }
      }
    });
  }

  // ---- Auto-dismiss success messages after a few seconds
  document.querySelectorAll(".flash.success").forEach(function (el) {
    setTimeout(function () {
      el.style.transition = "opacity .4s ease, transform .4s ease";
      el.style.opacity = "0";
      el.style.transform = "translateY(-4px)";
      setTimeout(function () { el.remove(); }, 420);
    }, 8000);
  });
})();
