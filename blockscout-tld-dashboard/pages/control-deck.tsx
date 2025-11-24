import { useState, useEffect } from 'react';
import useSWR from 'swr';

const fetcher = (url: string) => fetch(url).then((res) => res.json());

interface SystemStats {
  chainId: number;
  blockNumber: number;
  validators: number;
  tps: number;
  totalTx: number;
}

interface TLDStats {
  total: number;
  premium: number;
  active: number;
  revenue: string;
}

interface FranchiseStats {
  total: number;
  active: number;
  revenue: string;
}

export default function ControlDeck() {
  const [mounted, setMounted] = useState(false);

  useEffect(() => {
    setMounted(true);
  }, []);

  const { data: tlds } = useSWR('/api/tlds', fetcher, {
    refreshInterval: 10000,
  });

  const { data: franchises } = useSWR('/api/franchises', fetcher, {
    refreshInterval: 10000,
  });

  // Mock system stats - replace with real RPC calls
  const systemStats: SystemStats = {
    chainId: 1337,
    blockNumber: 12327,
    validators: 4,
    tps: 150,
    totalTx: 23,
  };

  const tldStats: TLDStats = {
    total: tlds?.tlds?.length || 155,
    premium: tlds?.tlds?.filter((t: any) => t.premium).length || 45,
    active: tlds?.tlds?.filter((t: any) => t.status === 'sold').length || 3,
    revenue: '$12.8M',
  };

  const franchiseStats: FranchiseStats = {
    total: franchises?.franchises?.length || 20,
    active: franchises?.franchises?.filter((f: any) => f.operator !== 'TBD').length || 9,
    revenue: '$3.2M',
  };

  if (!mounted) return null;

  return (
    <div className="min-h-screen bg-gradient-to-br from-slate-950 via-indigo-950 to-purple-950">
      {/* Header */}
      <header className="bg-black/40 backdrop-blur-xl border-b border-white/10">
        <div className="max-w-[1920px] mx-auto px-6 py-6">
          <div className="flex items-center justify-between">
            <div className="flex items-center gap-4">
              <div className="w-12 h-12 bg-gradient-to-br from-cyan-400 to-purple-500 rounded-xl flex items-center justify-center text-2xl">
                🦄
              </div>
              <div>
                <h1 className="text-3xl font-bold text-white tracking-tight">
                  Unykorn L1 Control Deck
                </h1>
                <p className="text-indigo-300 text-sm mt-1">
                  Sovereign Layer 1 • 155 Industry Verticals • Real-World Assets
                </p>
              </div>
            </div>
            <div className="flex items-center gap-6">
              <a
                href="https://scan.unykorn.org"
                target="_blank"
                rel="noopener noreferrer"
                className="text-cyan-400 hover:text-cyan-300 text-sm font-medium transition"
              >
                Block Explorer →
              </a>
              <a
                href="https://tld.unykorn.org"
                target="_blank"
                rel="noopener noreferrer"
                className="text-purple-400 hover:text-purple-300 text-sm font-medium transition"
              >
                TLD Dashboard →
              </a>
            </div>
          </div>
        </div>
      </header>

      <main className="max-w-[1920px] mx-auto px-6 py-8 space-y-8">
        {/* Layer 1: Chain Health */}
        <section>
          <h2 className="text-2xl font-bold text-white mb-4 flex items-center gap-2">
            <span className="text-cyan-400">⛓️</span>
            Layer 1: Chain Health
          </h2>
          <div className="grid grid-cols-1 md:grid-cols-4 gap-4">
            <div className="bg-black/30 backdrop-blur-lg rounded-xl p-6 border border-cyan-500/30 hover:border-cyan-500/60 transition">
              <div className="text-cyan-400 text-sm font-semibold uppercase tracking-wide">
                Chain ID
              </div>
              <div className="text-4xl font-bold text-white mt-2">{systemStats.chainId}</div>
              <div className="text-emerald-400 text-xs mt-2 flex items-center gap-1">
                <span className="w-2 h-2 bg-emerald-400 rounded-full animate-pulse"></span>
                LIVE
              </div>
            </div>

            <div className="bg-black/30 backdrop-blur-lg rounded-xl p-6 border border-white/10">
              <div className="text-indigo-300 text-sm font-semibold uppercase tracking-wide">
                Latest Block
              </div>
              <div className="text-4xl font-bold text-white mt-2">
                {systemStats.blockNumber.toLocaleString()}
              </div>
              <div className="text-slate-400 text-xs mt-2">Updated 5s ago</div>
            </div>

            <div className="bg-black/30 backdrop-blur-lg rounded-xl p-6 border border-white/10">
              <div className="text-indigo-300 text-sm font-semibold uppercase tracking-wide">
                Active Validators
              </div>
              <div className="text-4xl font-bold text-white mt-2">{systemStats.validators}</div>
              <div className="text-slate-400 text-xs mt-2">QBFT Consensus</div>
            </div>

            <div className="bg-black/30 backdrop-blur-lg rounded-xl p-6 border border-white/10">
              <div className="text-indigo-300 text-sm font-semibold uppercase tracking-wide">
                Throughput
              </div>
              <div className="text-4xl font-bold text-white mt-2">{systemStats.tps}</div>
              <div className="text-slate-400 text-xs mt-2">TPS capacity</div>
            </div>
          </div>
        </section>

        {/* Layer 2: TLD System */}
        <section>
          <h2 className="text-2xl font-bold text-white mb-4 flex items-center gap-2">
            <span className="text-purple-400">🌐</span>
            Layer 2: Domain System
          </h2>
          <div className="grid grid-cols-1 md:grid-cols-4 gap-4">
            <div className="bg-black/30 backdrop-blur-lg rounded-xl p-6 border border-purple-500/30 hover:border-purple-500/60 transition">
              <div className="text-purple-400 text-sm font-semibold uppercase tracking-wide">
                Total TLDs
              </div>
              <div className="text-4xl font-bold text-white mt-2">{tldStats.total}</div>
              <div className="text-slate-400 text-xs mt-2">Industry verticals</div>
            </div>

            <div className="bg-black/30 backdrop-blur-lg rounded-xl p-6 border border-white/10">
              <div className="text-indigo-300 text-sm font-semibold uppercase tracking-wide">
                Premium TLDs
              </div>
              <div className="text-4xl font-bold text-white mt-2">{tldStats.premium}</div>
              <div className="text-yellow-400 text-xs mt-2">High-value domains</div>
            </div>

            <div className="bg-black/30 backdrop-blur-lg rounded-xl p-6 border border-white/10">
              <div className="text-indigo-300 text-sm font-semibold uppercase tracking-wide">
                Active TLDs
              </div>
              <div className="text-4xl font-bold text-white mt-2">{tldStats.active}</div>
              <div className="text-emerald-400 text-xs mt-2">Sold & operating</div>
            </div>

            <div className="bg-black/30 backdrop-blur-lg rounded-xl p-6 border border-white/10">
              <div className="text-indigo-300 text-sm font-semibold uppercase tracking-wide">
                TLD Revenue
              </div>
              <div className="text-4xl font-bold text-white mt-2">{tldStats.revenue}</div>
              <div className="text-slate-400 text-xs mt-2">All-time volume</div>
            </div>
          </div>
        </section>

        {/* Layer 3: Franchise Economy */}
        <section>
          <h2 className="text-2xl font-bold text-white mb-4 flex items-center gap-2">
            <span className="text-pink-400">🏪</span>
            Layer 3: Franchise Economy
          </h2>
          <div className="grid grid-cols-1 md:grid-cols-4 gap-4">
            <div className="bg-black/30 backdrop-blur-lg rounded-xl p-6 border border-pink-500/30 hover:border-pink-500/60 transition">
              <div className="text-pink-400 text-sm font-semibold uppercase tracking-wide">
                Total Franchises
              </div>
              <div className="text-4xl font-bold text-white mt-2">{franchiseStats.total}</div>
              <div className="text-slate-400 text-xs mt-2">Issued slots</div>
            </div>

            <div className="bg-black/30 backdrop-blur-lg rounded-xl p-6 border border-white/10">
              <div className="text-indigo-300 text-sm font-semibold uppercase tracking-wide">
                Active Operators
              </div>
              <div className="text-4xl font-bold text-white mt-2">{franchiseStats.active}</div>
              <div className="text-emerald-400 text-xs mt-2">Operating businesses</div>
            </div>

            <div className="bg-black/30 backdrop-blur-lg rounded-xl p-6 border border-white/10">
              <div className="text-indigo-300 text-sm font-semibold uppercase tracking-wide">
                Revenue Split
              </div>
              <div className="text-2xl font-bold text-white mt-2">10/5/5/80</div>
              <div className="text-slate-400 text-xs mt-2">Protocol/TLD/Validator/Op</div>
            </div>

            <div className="bg-black/30 backdrop-blur-lg rounded-xl p-6 border border-white/10">
              <div className="text-indigo-300 text-sm font-semibold uppercase tracking-wide">
                Franchise Revenue
              </div>
              <div className="text-4xl font-bold text-white mt-2">{franchiseStats.revenue}</div>
              <div className="text-slate-400 text-xs mt-2">Operator earnings</div>
            </div>
          </div>
        </section>

        {/* Layer 4: Partner Rails */}
        <section>
          <h2 className="text-2xl font-bold text-white mb-4 flex items-center gap-2">
            <span className="text-amber-400">🤝</span>
            Layer 4: Partner Integrations
          </h2>
          <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
            <div className="bg-black/30 backdrop-blur-lg rounded-xl p-6 border border-white/10 hover:border-amber-500/60 transition">
              <div className="flex items-center justify-between mb-4">
                <h3 className="text-lg font-bold text-white">Optima Brands</h3>
                <span className="px-2 py-1 bg-emerald-500/20 text-emerald-400 text-xs font-semibold rounded">
                  LIVE
                </span>
              </div>
              <p className="text-slate-300 text-sm mb-4">
                OPUSD stablecoin + StableCredit lending protocol
              </p>
              <div className="text-slate-400 text-xs">
                Contract: 0x...2001
              </div>
            </div>

            <div className="bg-black/30 backdrop-blur-lg rounded-xl p-6 border border-white/10 hover:border-amber-500/60 transition">
              <div className="flex items-center justify-between mb-4">
                <h3 className="text-lg font-bold text-white">Optima-X</h3>
                <span className="px-2 py-1 bg-emerald-500/20 text-emerald-400 text-xs font-semibold rounded">
                  LIVE
                </span>
              </div>
              <p className="text-slate-300 text-sm mb-4">
                KYC/AML compliance + institutional settlement (OUSD)
              </p>
              <div className="text-slate-400 text-xs">
                Contract: 0x...2002
              </div>
            </div>

            <div className="bg-black/30 backdrop-blur-lg rounded-xl p-6 border border-white/10 hover:border-amber-500/60 transition">
              <div className="flex items-center justify-between mb-4">
                <h3 className="text-lg font-bold text-white">Privacy Layer</h3>
                <span className="px-2 py-1 bg-yellow-500/20 text-yellow-400 text-xs font-semibold rounded">
                  PHASE 1
                </span>
              </div>
              <p className="text-slate-300 text-sm mb-4">
                Sovereign privacy vaults + confidential transactions
              </p>
              <div className="text-slate-400 text-xs">
                Ready for deployment
              </div>
            </div>
          </div>
        </section>

        {/* Featured TLDs */}
        <section>
          <h2 className="text-2xl font-bold text-white mb-4 flex items-center gap-2">
            <span className="text-cyan-400">⭐</span>
            Featured TLDs
          </h2>
          <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
            <a
              href="https://scan.unykorn.org/address/0x0000000000000000000000000000000000010001"
              target="_blank"
              rel="noopener noreferrer"
              className="bg-black/30 backdrop-blur-lg rounded-xl p-6 border border-white/10 hover:border-cyan-400/70 transition group"
            >
              <div className="flex items-center justify-between mb-3">
                <span className="text-2xl font-bold text-white">.oil</span>
                <span className="px-2 py-1 bg-red-500/20 text-red-400 text-xs font-semibold rounded">
                  SOLD
                </span>
              </div>
              <p className="text-slate-300 text-sm mb-3">
                Oil & Gas tokenization ecosystem
              </p>
              <div className="flex items-center justify-between text-xs">
                <span className="text-slate-400">3 / 25 franchises</span>
                <span className="text-cyan-400 group-hover:text-cyan-300">View →</span>
              </div>
            </a>

            <a
              href="https://scan.unykorn.org/address/0x0000000000000000000000000000000000010003"
              target="_blank"
              rel="noopener noreferrer"
              className="bg-black/30 backdrop-blur-lg rounded-xl p-6 border border-white/10 hover:border-purple-400/70 transition group"
            >
              <div className="flex items-center justify-between mb-3">
                <span className="text-2xl font-bold text-white">.real</span>
                <span className="px-2 py-1 bg-red-500/20 text-red-400 text-xs font-semibold rounded">
                  SOLD
                </span>
              </div>
              <p className="text-slate-300 text-sm mb-3">
                Real estate tokenization & fractional ownership
              </p>
              <div className="flex items-center justify-between text-xs">
                <span className="text-slate-400">5 / 150 franchises</span>
                <span className="text-purple-400 group-hover:text-purple-300">View →</span>
              </div>
            </a>

            <a
              href="https://scan.unykorn.org/address/0x0000000000000000000000000000000000010007"
              target="_blank"
              rel="noopener noreferrer"
              className="bg-black/30 backdrop-blur-lg rounded-xl p-6 border border-white/10 hover:border-pink-400/70 transition group"
            >
              <div className="flex items-center justify-between mb-3">
                <span className="text-2xl font-bold text-white">.ai</span>
                <span className="px-2 py-1 bg-emerald-500/20 text-emerald-400 text-xs font-semibold rounded">
                  AVAILABLE
                </span>
              </div>
              <p className="text-slate-300 text-sm mb-3">
                AI & Machine Learning vertical
              </p>
              <div className="flex items-center justify-between text-xs">
                <span className="text-slate-400">0 / 50 franchises</span>
                <span className="text-pink-400 group-hover:text-pink-300">View →</span>
              </div>
            </a>
          </div>
        </section>

        {/* Quick Links */}
        <section>
          <h2 className="text-2xl font-bold text-white mb-4">Quick Links</h2>
          <div className="grid grid-cols-2 md:grid-cols-4 gap-4">
            <a
              href="https://scan.unykorn.org"
              className="bg-black/30 backdrop-blur-lg rounded-lg p-4 border border-white/10 hover:border-cyan-400/70 transition text-center"
            >
              <div className="text-2xl mb-2">🔍</div>
              <div className="text-white font-semibold text-sm">Block Explorer</div>
            </a>
            <a
              href="https://tld.unykorn.org"
              className="bg-black/30 backdrop-blur-lg rounded-lg p-4 border border-white/10 hover:border-purple-400/70 transition text-center"
            >
              <div className="text-2xl mb-2">🌐</div>
              <div className="text-white font-semibold text-sm">TLD Dashboard</div>
            </a>
            <a
              href="https://github.com/kevanbtc/UnyKorn-L1"
              className="bg-black/30 backdrop-blur-lg rounded-lg p-4 border border-white/10 hover:border-pink-400/70 transition text-center"
            >
              <div className="text-2xl mb-2">📁</div>
              <div className="text-white font-semibold text-sm">GitHub Repo</div>
            </a>
            <a
              href="https://scan.unykorn.org/address/0x1A6C2CdB34551226ba870cE9D6B276963DC6Ca19"
              className="bg-black/30 backdrop-blur-lg rounded-lg p-4 border border-white/10 hover:border-amber-400/70 transition text-center"
            >
              <div className="text-2xl mb-2">🧬</div>
              <div className="text-white font-semibold text-sm">Genesis DNA</div>
            </a>
          </div>
        </section>
      </main>

      {/* Footer */}
      <footer className="bg-black/40 backdrop-blur-xl border-t border-white/10 mt-12">
        <div className="max-w-[1920px] mx-auto px-6 py-6">
          <div className="flex items-center justify-between text-sm">
            <div className="text-slate-400">
              © 2025 Unykorn L1. Sovereign Layer 1 for Real-World Assets.
            </div>
            <div className="flex items-center gap-4">
              <a href="#" className="text-slate-400 hover:text-white transition">
                Documentation
              </a>
              <a href="#" className="text-slate-400 hover:text-white transition">
                API
              </a>
              <a href="#" className="text-slate-400 hover:text-white transition">
                Support
              </a>
            </div>
          </div>
        </div>
      </footer>
    </div>
  );
}
