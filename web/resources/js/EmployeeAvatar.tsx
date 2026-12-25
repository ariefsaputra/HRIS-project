import { useState } from 'react';

/** Shows the employee photo, or the initials when there is no photo or it cannot be loaded. */
export default function EmployeeAvatar({ url, name, className }: { url: string | null; name: string; className: string }) {
    const [brokenUrl, setBrokenUrl] = useState<string | null>(null);
    const initials = name.trim().split(/\s+/).slice(0, 2).map((part) => part[0]).join('').toUpperCase();

    return <span className={`flex shrink-0 items-center justify-center overflow-hidden bg-[#dceee0] font-bold text-[#246848] ${className}`}>
        {url && url !== brokenUrl ? <img src={url} alt={`Foto ${name}`} loading="lazy" onError={() => setBrokenUrl(url)} className="h-full w-full object-cover" /> : <span aria-hidden="true">{initials}</span>}
    </span>;
}
