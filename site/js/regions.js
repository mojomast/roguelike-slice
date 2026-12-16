(function () {
	"use strict";
	var list = document.querySelector(".region-tabs");
	if (!list) return;
	var tabs = Array.from(list.querySelectorAll(".region-tab"));
	var panels = tabs.map(function (tab) { return document.getElementById(tab.hash.slice(1)); });
	if (panels.some(function (panel) { return !panel; })) return;
	list.setAttribute("role", "tablist");
	tabs.forEach(function (tab, index) {
		tab.setAttribute("role", "tab");
		tab.setAttribute("aria-controls", panels[index].id);
		panels[index].setAttribute("role", "tabpanel");
		panels[index].setAttribute("aria-labelledby", tab.id);
		panels[index].tabIndex = 0;
	});
	function select(index, focus) {
		tabs.forEach(function (tab, n) {
			tab.setAttribute("aria-selected", String(n === index));
			tab.tabIndex = n === index ? 0 : -1;
			panels[n].hidden = n !== index;
		});
		if (focus) {
			tabs[index].focus({ preventScroll: true });
			var left = tabs[index].offsetLeft - list.offsetLeft;
			if (left < list.scrollLeft) list.scrollLeft = left;
			if (left + tabs[index].offsetWidth > list.scrollLeft + list.clientWidth) list.scrollLeft = left + tabs[index].offsetWidth - list.clientWidth;
		}
	}
	function selectHash() {
		var index = tabs.findIndex(function (tab) { return tab.hash === window.location.hash; });
		select(index < 0 ? 0 : index, false);
	}
	tabs.forEach(function (tab, index) {
		tab.addEventListener("click", function (event) {
			event.preventDefault();
			select(index, true);
		});
		tab.addEventListener("keydown", function (event) {
			var next = index;
			if (event.key === "ArrowRight") next = (index + 1) % tabs.length;
			else if (event.key === "ArrowLeft") next = (index + tabs.length - 1) % tabs.length;
			else if (event.key === "Home") next = 0;
			else if (event.key === "End") next = tabs.length - 1;
			else if (event.key !== " ") return;
			event.preventDefault();
			select(next, true);
		});
	});
	window.addEventListener("hashchange", selectHash);
	selectHash();
})();
