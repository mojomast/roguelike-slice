(function () {
	"use strict";
	var gallery = document.querySelector(".build-gallery");
	if (!gallery) return;
	var chips = Array.from(document.querySelectorAll(".build-chip"));
	var dialog = document.getElementById("build-lightbox");
	var lightImg = document.getElementById("build-lightbox-img");
	var caption = document.getElementById("build-lightbox-caption");
	chips.forEach(function (chip) {
		chip.addEventListener("click", function () {
			chips.forEach(function (other) { other.setAttribute("aria-pressed", String(other === chip)); });
			// One filter pass composes the search query and build category.
			document.dispatchEvent(new Event("manual:filter"));
		});
	});
	gallery.addEventListener("click", function (event) {
		var link = event.target.closest(".build-shot");
		if (!link || !dialog || !lightImg || typeof dialog.showModal !== "function") return;
		var img = link.querySelector("img");
		if (!img) return;
		event.preventDefault();
		lightImg.src = link.getAttribute("href");
		lightImg.alt = img.alt || "";
		caption.textContent = img.alt || "";
		dialog.showModal();
	});
	if (dialog) {
		dialog.querySelector(".build-close").addEventListener("click", function () { dialog.close(); });
		dialog.addEventListener("click", function (event) {
			if (event.target !== dialog) return;
			var rect = dialog.getBoundingClientRect();
			if (event.clientX < rect.left || event.clientX > rect.right || event.clientY < rect.top || event.clientY > rect.bottom) dialog.close();
		});
	}
})();
