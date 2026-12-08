# Oakwood Subdivision — Unified Design System

Single source of truth for design tokens across **Admin Panel** (`src/admin-panel`), **Guardhouse Client** (`src/client`), and **Flutter Mobile App** (`src/Mobile`).

---

## 1. Brand & Semantic Color Tokens

### Brand (Oakwood Emerald)
| Token | Light Mode | Dark Mode | Usage |
| --- | --- | --- | --- |
| `primary` | `#059669` (Emerald 600) | `#10B981` (Emerald 500) | Primary buttons, active nav, key accents |
| `primary-hover` | `#047857` (Emerald 700) | `#059669` (Emerald 600) | Hover/pressed primary states |
| `primary-muted` | `#ECFDF5` (Emerald 50) | `rgba(16, 185, 129, 0.14)` | Soft active pills, subtle highlight backgrounds |
| `secondary` | `#10B981` (Emerald 500) | `#34D399` (Emerald 400) | Secondary indicators, live dots, gradient stops |
| `accent` | `#34D399` (Emerald 400) | `#6EE7B7` (Emerald 300) | Glow accents, active text on dark surfaces |
| `hero-from` | `#065F46` (Emerald 800) | `#064E3B` (Emerald 900) | Mobile hero header gradient start |
| `hero-to` | `#059669` (Emerald 600) | `#047857` (Emerald 700) | Mobile hero header gradient end |

### Neutrals & Surfaces (Slate + Deep Forest Obsidian)
| Token | Light Mode | Dark Mode | Usage |
| --- | --- | --- | --- |
| `surface` / `bg-app` | `#F8FBF9` | `#050806` | Root page/scaffold canvas |
| `surface-card` / `bg-card` | `#FFFFFF` | `#0B120E` | Solid elevated cards (Mobile) / base card surface |
| `surface-subtle` / `bg-subtle` | `#F1F7F4` | `#121C16` | Inputs, nested tiles, muted icon wells |
| `glass-panel` (Web) | `rgba(255, 255, 255, 0.92)` | `rgba(10, 16, 13, 0.92)` | Primary web containers (`blur(16px)`) |
| `glass-panel-subtle` (Web) | `rgba(255, 255, 255, 0.76)` | `rgba(14, 22, 18, 0.78)` | Secondary web panels (`blur(12px)`) |
| `ink` / `text-main` | `#0F172A` (Slate 900) | `#F8FAFC` (Slate 50) | Primary text |
| `neutral` / `text-muted` | `#475569` (Slate 600) | `#94A3B8` (Slate 400) | Secondary/body text (WCAG AA contrast) |
| `neutral-subtle` | `#64748B` (Slate 500) | `#64748B` (Slate 500) | Captions, placeholders, metadata |
| `border` | `rgba(16, 185, 129, 0.16)` / `#DCE7E1` | `rgba(16, 185, 129, 0.22)` / `#1B2D23` | Card and panel dividers |
| `border-muted` | `#E8F0EC` | `#132019` | Subtle hairlines, table row dividers |

### Semantic Status Tokens
| Status | Role | Text (Light / Dark) | Background (Light / Dark) | Border (Light / Dark) |
| --- | --- | --- | --- | --- |
| **Authorized / Entry / Success** | Emerald | `#047857` / `#34D399` | `#ECFDF5` / `rgba(16, 185, 129, 0.15)` | `#A7F3D0` / `rgba(16, 185, 129, 0.32)` |
| **Denied / Alert / Error** | Rose | `#BE123C` / `#FDA4AF` | `#FFF1F2` / `rgba(244, 63, 94, 0.16)` | `#FECDD3` / `rgba(244, 63, 94, 0.34)` |
| **Pending / Warning** | Amber | `#B45309` / `#FCD34D` | `#FFFBEB` / `rgba(245, 158, 11, 0.16)` | `#FDE68A` / `rgba(245, 158, 11, 0.34)` |
| **Exit / Info** | Blue | `#1D4ED8` / `#93C5FD` | `#EFF6FF` / `rgba(59, 130, 246, 0.16)` | `#BFDBFE` / `rgba(59, 130, 246, 0.34)` |

---

## 2. Typography

| Role | Font Family | CSS Variable / Flutter Helper | Usage |
| --- | --- | --- | --- |
| **UI & Body** | `Instrument Sans` | `--font-sans` / `AppTypography.sans` | Headings, labels, body copy, buttons, forms |
| **Brand / Display Serif** | `Cormorant Garamond` | `--font-serif` / `AppTypography.serif` | Oakwood brand wordmark, hero display accents |
| **Monospace / Plates & Logs** | `JetBrains Mono` | `--font-mono` / `AppTypography.mono` | License plate badges, timestamps, gate/log codes, tabular metrics |

---

## 3. Theme Mode & Persistence

- **Modes:** `light` (Emerald Light) and `dark` (Emerald Dark) across all 3 apps.
- **First-Launch Default:** Always **Emerald Light** until the user toggles.
- **Storage Keys:**
  - Admin Panel: `localStorage['gate_admin_theme']` (`'light' | 'dark'`)
  - Guardhouse Client: `localStorage['gate_client_theme']` (`'light' | 'dark'`)
  - Flutter Mobile: `SecureStorage` theme mode (`'light' | 'dark'`, migrating legacy palette key `'obsidian'`/`'dark'` -> `'dark'`, all others -> `'light'`)
- **Mobile Splash Screen:** Always renders clean Emerald Light (`#FFFFFF` -> `#F8FBF9` -> `#ECFDF5`) with Oakwood Emerald rings (`#059669`) and Cormorant Garamond / Instrument Sans wordmark.

---

## 4. Surfaces & Motion

- **Web (`admin-panel` & `client`):** Hybrid frosted glass panels (`.glass-panel`, `.glass-panel-subtle`, `.glass-pill`) over soft radial Emerald ambient backgrounds (`#F8FBF9` light / `#050806` dark).
- **Mobile (`src/Mobile`):** Crisp elevated solid cards (`#FFFFFF` light / `#0B120E` dark) with subtle emerald-tinted hairline borders for 60fps scroll performance; frosted glass (`BackdropFilter`) reserved for the floating bottom navigation bar and auth overlays.
- **Accessibility:** Reduced-motion media query respected on Web (`@media (prefers-reduced-motion: reduce)`), visible focus rings (`#10B981`), and WCAG AA contrast for text/status badges in both Light and Dark modes.
