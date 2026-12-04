"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import { useState } from "react";
import { allSections, isLinkActive } from "./navConfig";

type IconName = "home" | "lineup" | "standings" | "calendar" | "menu" | "close";

const NAV: { href: string; icon: IconName; label: string }[] = [
  { href: "/dashboard", icon: "home",      label: "Home" },
  { href: "/lineup",    icon: "lineup",    label: "Formaz." },
  { href: "/standings", icon: "standings", label: "Classif." },
  { href: "/calendar",  icon: "calendar",  label: "Calend." },
];

/** Icone a linea, tutte nello stesso stile (colore = colore del testo). */
function NavIcon({ name, active }: { name: IconName; active: boolean }) {
  const common = {
    width: 22,
    height: 22,
    viewBox: "0 0 24 24",
    fill: "none",
    stroke: "currentColor",
    strokeWidth: active ? 2.2 : 1.8,
    strokeLinecap: "round" as const,
    strokeLinejoin: "round" as const,
    "aria-hidden": true,
  };
  switch (name) {
    case "home":
      return (
        <svg {...common}>
          <path d="M3 10.5 12 3l9 7.5" />
          <path d="M5 9.5V20a1 1 0 0 0 1 1h4v-6h4v6h4a1 1 0 0 0 1-1V9.5" />
        </svg>
      );
    case "lineup":
      return (
        <svg {...common}>
          <rect x="5" y="4" width="14" height="17" rx="2" />
          <path d="M9 4V3h6v1" />
          <path d="M9 10h6M9 14h6M9 18h3" />
        </svg>
      );
    case "standings":
      return (
        <svg {...common}>
          <path d="M8 4h8v5a4 4 0 0 1-8 0V4Z" />
          <path d="M8 6H5v1a3 3 0 0 0 3 3M16 6h3v1a3 3 0 0 1-3 3" />
          <path d="M12 13v4M8.5 21h7M10 17h4l.5 4h-5l.5-4Z" />
        </svg>
      );
    case "calendar":
      return (
        <svg {...common}>
          <rect x="3.5" y="5" width="17" height="15.5" rx="2" />
          <path d="M3.5 10h17M8 3v4M16 3v4" />
          <path d="M8 14h2M14 14h2M8 17h2" />
        </svg>
      );
    case "menu":
      return (
        <svg {...common}>
          <path d="M4 7h16M4 12h16M4 17h16" />
        </svg>
      );
    case "close":
      return (
        <svg {...common}>
          <path d="M6 6l12 12M18 6 6 18" />
        </svg>
      );
  }
}

export default function BottomNav({ isAdmin = false }: { isAdmin?: boolean }) {
  const path = usePathname();
  // Il pannello "Altro" resta aperto solo sulla pagina in cui e' stato
  // aperto: cambiando pagina si chiude da solo (senza effetti).
  const [openOnPath, setOpenOnPath] = useState<string | null>(null);
  const moreOpen = openOnPath === path;
  const setMoreOpen = (open: boolean | ((v: boolean) => boolean)) => {
    const next = typeof open === "function" ? open(moreOpen) : open;
    setOpenOnPath(next ? path : null);
  };

  const sections = allSections(isAdmin);
  // "Altro" e' evidenziato quando si e' in una pagina che non ha un tasto proprio
  const onMainTab = NAV.some((item) => isLinkActive(path, item.href));

  return (
    <>
      {/* Pannello "Altro": tutte le sezioni, raggruppate */}
      {moreOpen && (
        <div className="xl:hidden fixed inset-0 z-[110]" role="dialog" aria-modal="true" aria-label="Tutte le sezioni">
          <button
            type="button"
            aria-label="Chiudi"
            className="absolute inset-0 bg-black/40"
            onClick={() => setMoreOpen(false)}
          />
          <div className="absolute bottom-16 inset-x-0 max-h-[75vh] overflow-y-auto bg-white rounded-t-2xl shadow-2xl px-4 pt-3 pb-4 max-w-lg mx-auto">
            <div className="w-10 h-1 bg-gray-300 rounded-full mx-auto mb-3" />
            <div className="space-y-4">
              {sections.map((section) => (
                <div key={section.title}>
                  <p className="text-[11px] font-semibold text-gray-400 uppercase tracking-wide mb-1.5 px-1">
                    {section.title}
                  </p>
                  <div className="grid grid-cols-3 gap-2">
                    {section.links.map((l) => {
                      const active = isLinkActive(path, l.href);
                      return (
                        <Link
                          key={l.href}
                          href={l.href}
                          onClick={() => setMoreOpen(false)}
                          className={`flex flex-col items-center justify-center gap-1 rounded-xl py-2.5 px-1 text-xs font-medium text-center transition-colors ${
                            active
                              ? "bg-green-600 text-white"
                              : "bg-gray-50 text-gray-700 hover:bg-gray-100"
                          }`}
                        >
                          <span className="text-xl leading-none">{l.icon}</span>
                          <span className="leading-tight">{l.label}</span>
                        </Link>
                      );
                    })}
                  </div>
                </div>
              ))}
            </div>
          </div>
        </div>
      )}

      <nav className="xl:hidden fixed bottom-0 inset-x-0 bg-white border-t border-gray-200 z-[100] shadow-[0_-2px_10px_rgba(0,0,0,0.07)]">
        <div className="flex h-16 max-w-lg mx-auto">
          {NAV.map((item) => {
            const active = !moreOpen && isLinkActive(path, item.href);
            return (
              <Link
                key={item.href}
                href={item.href}
                className={`relative flex-1 flex flex-col items-center justify-center gap-0.5
                  text-[10px] font-medium transition-colors select-none
                  ${
                    active
                      ? "text-green-700 font-semibold"
                      : "text-gray-500 hover:text-gray-700"
                  }`}
              >
                {active && (
                  <span className="absolute top-0 left-1/2 -translate-x-1/2 w-8 h-0.5 bg-green-600 rounded-b-full" />
                )}
                <span
                  className={`flex items-center justify-center w-10 h-7 rounded-full transition-colors ${
                    active ? "bg-green-50" : ""
                  }`}
                >
                  <NavIcon name={item.icon} active={active} />
                </span>
                <span className="leading-tight">{item.label}</span>
              </Link>
            );
          })}

          {/* Altro: apre il pannello con tutte le sezioni */}
          {(() => {
            const active = moreOpen || !onMainTab;
            return (
              <button
                type="button"
                onClick={() => setMoreOpen((v) => !v)}
                aria-expanded={moreOpen}
                className={`relative flex-1 flex flex-col items-center justify-center gap-0.5
                  text-[10px] font-medium transition-colors select-none
                  ${active ? "text-green-700 font-semibold" : "text-gray-500 hover:text-gray-700"}`}
              >
                {active && (
                  <span className="absolute top-0 left-1/2 -translate-x-1/2 w-8 h-0.5 bg-green-600 rounded-b-full" />
                )}
                <span className={`flex items-center justify-center w-10 h-7 rounded-full transition-colors ${active ? "bg-green-50" : ""}`}>
                  <NavIcon name={moreOpen ? "close" : "menu"} active={active} />
                </span>
                <span className="leading-tight">Altro</span>
              </button>
            );
          })()}
        </div>
      </nav>
    </>
  );
}
