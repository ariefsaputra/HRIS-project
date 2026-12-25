import { router, usePage } from '@inertiajs/react';
import { useEffect, useRef, useState, type ComponentType, type KeyboardEvent, type ReactNode } from 'react';

export type PortalTab = {
    id: string;
    label: string;
    icon: ComponentType<{ size?: number; weight?: 'regular' | 'fill' }>;
    count?: number;
    /** Explains why the tab needs attention; shown as a dot next to the label. */
    attention?: string | null;
};

/** Keeps the open tab in the URL hash, so it survives a reload, a shared link, and the redirect after saving a form. */
export function useHashTab(tabs: PortalTab[]) {
    const { url } = usePage();
    const [active, setActive] = useState(() => tabs.find((tab) => `#${tab.id}` === window.location.hash)?.id ?? tabs[0].id);

    useEffect(() => {
        const [path, hash = ''] = url.split('#');
        const wanted = active === tabs[0].id ? '' : active;
        if (hash !== wanted) {
            router.replace({ url: wanted ? `${path}#${wanted}` : path, preserveScroll: true, preserveState: true });
        }
    }, [active, url]);

    return [active, setActive] as const;
}

export function TabList({ tabs, active, onChange, label }: { tabs: PortalTab[]; active: string; onChange: (id: string) => void; label: string }) {
    const list = useRef<HTMLDivElement>(null);

    useEffect(() => {
        const strip = list.current;
        const tab = strip?.querySelector<HTMLElement>('[aria-selected="true"]');
        if (strip && tab) strip.scrollTo({ left: tab.offsetLeft - (strip.clientWidth - tab.offsetWidth) / 2 });
    }, [active]);

    function move(event: KeyboardEvent<HTMLDivElement>) {
        const index = tabs.findIndex((tab) => tab.id === active);
        const target = { ArrowRight: (index + 1) % tabs.length, ArrowLeft: (index - 1 + tabs.length) % tabs.length, Home: 0, End: tabs.length - 1 }[event.key];
        if (target === undefined) return;
        event.preventDefault();
        onChange(tabs[target].id);
        list.current?.querySelectorAll<HTMLElement>('[role="tab"]')[target].focus({ preventScroll: true });
    }

    return <div ref={list} role="tablist" aria-label={label} onKeyDown={move} className="relative flex gap-1 overflow-x-auto scroll-smooth px-3 [scrollbar-width:none] motion-reduce:scroll-auto sm:px-4 [&::-webkit-scrollbar]:hidden">
        {tabs.map(({ id, label: text, icon: Icon, count, attention }) => {
            const selected = id === active;

            return <button key={id} type="button" role="tab" id={`tab-${id}`} aria-controls={`panel-${id}`} aria-selected={selected} tabIndex={selected ? 0 : -1} onClick={() => onChange(id)} className={`group relative flex shrink-0 items-center gap-2 rounded-t-xl px-3 py-4 text-xs font-semibold whitespace-nowrap transition-colors outline-none focus-visible:ring-2 focus-visible:ring-[#176748] focus-visible:ring-inset after:absolute after:inset-x-3 after:bottom-0 after:h-[3px] after:rounded-t-full after:bg-[#c9a24a] after:transition-transform after:duration-300 motion-reduce:after:transition-none ${selected ? 'text-[#145b3e] after:scale-x-100' : 'text-[#6b7d72] after:scale-x-0 hover:text-[#145b3e]'}`}>
                <Icon size={17} weight={selected ? 'fill' : 'regular'} />
                {text}
                {count !== undefined && count > 0 && <span className={`rounded-full px-1.5 py-0.5 text-[10px] leading-none ${selected ? 'bg-[#e6f4ee] text-[#145b3e]' : 'bg-[#f0f3f0] text-[#6b7d72]'}`}>{count}</span>}
                {attention && <span title={attention} className="h-1.5 w-1.5 rounded-full bg-[#d6962b]"><span className="sr-only">{attention}</span></span>}
            </button>;
        })}
    </div>;
}

/** Hidden panels stay mounted, so a half-filled form is kept while the user looks at another tab. */
export function TabPanel({ id, active, children }: { id: string; active: string; children: ReactNode }) {
    return <div role="tabpanel" id={`panel-${id}`} aria-labelledby={`tab-${id}`} hidden={id !== active} className="animate-in duration-300 fade-in slide-in-from-bottom-1 motion-reduce:animate-none">{children}</div>;
}
