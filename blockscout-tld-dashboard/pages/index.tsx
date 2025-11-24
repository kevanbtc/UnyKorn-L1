import { useState, useEffect } from 'react';
import useSWR from 'swr';

const fetcher = (url: string) => fetch(url).then((res) => res.json());

export default function Home() {
  const [categoryFilter, setCategoryFilter] = useState('all');
  const [statusFilter, setStatusFilter] = useState('all');
  const [premiumOnly, setPremiumOnly] = useState(false);

  const { data: tldsData, error } = useSWR(
    `/api/tlds?category=${categoryFilter}&status=${statusFilter}&premium=${premiumOnly}`,
    fetcher,
    { refreshInterval: 10000 }
  );

  const { data: franchisesData } = useSWR('/api/franchises', fetcher, {
    refreshInterval: 10000,
  });

  const categories = [
    'all', 'tech', 'energy', 'sports', 'finance', 'real-estate',
    'healthcare', 'entertainment', 'legal', 'education'
  ];

  return (
    <div className="min-h-screen bg-gradient-to-br from-indigo-950 via-purple-900 to-pink-900">
      {/* Header */}
      <header className="bg-black/30 backdrop-blur-lg border-b border-white/10">
        <div className="max-w-7xl mx-auto px-4 py-6">
          <div className="flex items-center justify-between">
            <div>
              <h1 className="text-3xl font-bold text-white">
                🦄 Unykorn TLD Networks
              </h1>
              <p className="text-indigo-200 mt-1">
                150+ Industry Verticals • On-Chain Franchise Economy
              </p>
            </div>
            <div className="text-right">
              <div className="text-sm text-indigo-300">Chain ID</div>
              <div className="text-2xl font-bold text-white">1337</div>
            </div>
          </div>
        </div>
      </header>

      <main className="max-w-7xl mx-auto px-4 py-8">
        {/* Stats Overview */}
        <div className="grid grid-cols-1 md:grid-cols-4 gap-4 mb-8">
          <div className="bg-white/10 backdrop-blur-lg rounded-lg p-6 border border-white/20">
            <div className="text-indigo-300 text-sm font-semibold">Total TLDs</div>
            <div className="text-3xl font-bold text-white mt-2">
              {tldsData?.count || 155}
            </div>
            <div className="text-green-400 text-xs mt-1">+5 this month</div>
          </div>

          <div className="bg-white/10 backdrop-blur-lg rounded-lg p-6 border border-white/20">
            <div className="text-indigo-300 text-sm font-semibold">Premium TLDs</div>
            <div className="text-3xl font-bold text-white mt-2">
              {tldsData?.tlds?.filter((t: any) => t.premium).length || 45}
            </div>
            <div className="text-yellow-400 text-xs mt-1">High value</div>
          </div>

          <div className="bg-white/10 backdrop-blur-lg rounded-lg p-6 border border-white/20">
            <div className="text-indigo-300 text-sm font-semibold">Franchises</div>
            <div className="text-3xl font-bold text-white mt-2">
              {franchisesData?.count || 20}
            </div>
            <div className="text-blue-400 text-xs mt-1">Active operators</div>
          </div>

          <div className="bg-white/10 backdrop-blur-lg rounded-lg p-6 border border-white/20">
            <div className="text-indigo-300 text-sm font-semibold">Total Volume</div>
            <div className="text-3xl font-bold text-white mt-2">$12.8M</div>
            <div className="text-pink-400 text-xs mt-1">All-time</div>
          </div>
        </div>

        {/* Filters */}
        <div className="bg-white/10 backdrop-blur-lg rounded-lg p-6 border border-white/20 mb-6">
          <div className="flex flex-wrap gap-4 items-center">
            <div>
              <label className="text-indigo-300 text-sm font-semibold block mb-2">
                Category
              </label>
              <select
                value={categoryFilter}
                onChange={(e) => setCategoryFilter(e.target.value)}
                className="bg-black/30 text-white border border-white/20 rounded-lg px-4 py-2 focus:outline-none focus:border-indigo-500"
              >
                {categories.map((cat) => (
                  <option key={cat} value={cat}>
                    {cat.charAt(0).toUpperCase() + cat.slice(1)}
                  </option>
                ))}
              </select>
            </div>

            <div>
              <label className="text-indigo-300 text-sm font-semibold block mb-2">
                Status
              </label>
              <select
                value={statusFilter}
                onChange={(e) => setStatusFilter(e.target.value)}
                className="bg-black/30 text-white border border-white/20 rounded-lg px-4 py-2 focus:outline-none focus:border-indigo-500"
              >
                <option value="all">All</option>
                <option value="available">Available</option>
                <option value="sold">Sold</option>
                <option value="reserved">Reserved</option>
              </select>
            </div>

            <div className="flex items-end">
              <label className="flex items-center gap-2 cursor-pointer">
                <input
                  type="checkbox"
                  checked={premiumOnly}
                  onChange={(e) => setPremiumOnly(e.target.checked)}
                  className="w-5 h-5 rounded border-white/20 bg-black/30"
                />
                <span className="text-indigo-300 text-sm font-semibold">
                  Premium Only
                </span>
              </label>
            </div>
          </div>
        </div>

        {/* TLD Grid */}
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
          {error && (
            <div className="col-span-full text-center py-12 text-red-400">
              Error loading TLDs
            </div>
          )}

          {!tldsData && !error && (
            <div className="col-span-full text-center py-12 text-indigo-300">
              Loading TLDs...
            </div>
          )}

          {tldsData?.tlds?.map((tld: any) => (
            <div
              key={tld.label}
              className="bg-white/10 backdrop-blur-lg rounded-lg p-6 border border-white/20 hover:border-indigo-500 transition-all cursor-pointer group"
            >
              <div className="flex items-start justify-between mb-4">
                <div>
                  <div className="text-3xl font-bold text-white group-hover:text-indigo-400 transition-colors">
                    .{tld.label}
                  </div>
                  <div className="text-sm text-indigo-300 mt-1">
                    {tld.category}
                  </div>
                </div>
                <div className="flex flex-col gap-2">
                  {tld.premium && (
                    <span className="bg-yellow-500/20 text-yellow-300 text-xs px-2 py-1 rounded-full border border-yellow-500/50">
                      Premium
                    </span>
                  )}
                  <span
                    className={`text-xs px-2 py-1 rounded-full border ${
                      tld.status === 'available'
                        ? 'bg-green-500/20 text-green-300 border-green-500/50'
                        : tld.status === 'sold'
                        ? 'bg-red-500/20 text-red-300 border-red-500/50'
                        : 'bg-blue-500/20 text-blue-300 border-blue-500/50'
                    }`}
                  >
                    {tld.status}
                  </span>
                </div>
              </div>

              <p className="text-indigo-200 text-sm mb-4 line-clamp-2">
                {tld.description}
              </p>

              <div className="border-t border-white/10 pt-4 mt-4">
                <div className="flex justify-between items-center text-sm">
                  <span className="text-indigo-300">Max Franchises</span>
                  <span className="text-white font-semibold">
                    {tld.onChain
                      ? `${tld.onChain.franchisesIssued} / ${tld.maxFranchises}`
                      : tld.maxFranchises}
                  </span>
                </div>
                {tld.onChain && (
                  <div className="mt-2">
                    <div className="w-full bg-white/10 rounded-full h-2">
                      <div
                        className="bg-gradient-to-r from-indigo-500 to-pink-500 h-2 rounded-full"
                        style={{
                          width: `${
                            (parseInt(tld.onChain.franchisesIssued) /
                              tld.maxFranchises) *
                            100
                          }%`,
                        }}
                      />
                    </div>
                  </div>
                )}
              </div>

              {tld.onChain && (
                <div className="mt-4 text-xs text-indigo-400">
                  <div className="truncate">
                    Master: {tld.onChain.masterOwner.slice(0, 10)}...
                  </div>
                </div>
              )}
            </div>
          ))}
        </div>

        {/* Featured Franchises */}
        {franchisesData && franchisesData.franchises?.length > 0 && (
          <div className="mt-12">
            <h2 className="text-2xl font-bold text-white mb-6">
              🏢 Featured Franchises
            </h2>
            <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
              {franchisesData.franchises.slice(0, 6).map((franchise: any, idx: number) => (
                <div
                  key={idx}
                  className="bg-white/10 backdrop-blur-lg rounded-lg p-6 border border-white/20"
                >
                  <div className="flex justify-between items-start mb-3">
                    <div>
                      <h3 className="text-xl font-bold text-white">
                        {franchise.name}
                      </h3>
                      <div className="text-indigo-300 text-sm mt-1">
                        .{franchise.tld} • {franchise.region}
                      </div>
                    </div>
                    {franchise.tokenId && (
                      <span className="bg-indigo-500/20 text-indigo-300 text-xs px-2 py-1 rounded-full border border-indigo-500/50">
                        #{franchise.tokenId}
                      </span>
                    )}
                  </div>

                  <div className="grid grid-cols-2 gap-4 mt-4">
                    <div>
                      <div className="text-indigo-300 text-xs">Price</div>
                      <div className="text-white font-semibold">
                        ${franchise.franchisePrice?.toLocaleString() || 'TBD'}
                      </div>
                    </div>
                    <div>
                      <div className="text-indigo-300 text-xs">Projected Yield</div>
                      <div className="text-green-400 font-semibold">
                        ${franchise.projectedYield?.toLocaleString() || 'TBD'}/yr
                      </div>
                    </div>
                  </div>
                </div>
              ))}
            </div>
          </div>
        )}
      </main>

      {/* Footer */}
      <footer className="bg-black/30 backdrop-blur-lg border-t border-white/10 mt-12">
        <div className="max-w-7xl mx-auto px-4 py-6 text-center">
          <p className="text-indigo-300 text-sm">
            Powered by Unykorn L1 • Chain ID 1337 •{' '}
            <a
              href="https://scan.unykorn.org"
              className="text-indigo-400 hover:text-indigo-300"
            >
              Block Explorer
            </a>
          </p>
        </div>
      </footer>
    </div>
  );
}
