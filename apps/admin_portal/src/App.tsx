import { useState } from 'react';
import { 
  Store, 
  Bike, 
  FileText, 
  Send, 
  Activity, 
  Navigation,
  Lock,
  Check,
  X
} from 'lucide-react';

interface OrderDispatchItem {
  id: string;
  orderNumber: string;
  merchantName: string;
  merchantAddress: string;
  customerAddress: string;
  orderStatus: string;
  deliveryStatus: string;
  driverFeeKhr: number;
  driverFeeUsd: number;
  totalKhr: number;
  totalUsd: number;
  createdAt: string;
}

interface PendingDriver {
  id: string;
  name: string;
  phone: string;
  vehicleType: string;
  plateNumber: string;
  appliedAt: string;
  documents: {
    nationalId: string;
    driverLicense: string;
    vehicleRegistration: string;
  };
}

export default function App() {
  const [activeTab, setActiveTab] = useState<'overview' | 'dispatch' | 'drivers' | 'merchants' | 'audit'>('dispatch');
  const [currentAdmin, setCurrentAdmin] = useState<'founder_1' | 'founder_2'>('founder_1');
  const [lang, setLang] = useState<'km' | 'en'>('km');

  const [dispatchQueue, setDispatchQueue] = useState<OrderDispatchItem[]>([
    {
      id: 'job-1',
      orderNumber: 'ORD-20261108-9910',
      merchantName: 'គុយទាវភ្នំពេញ សាខាបឹងកេងកង',
      merchantAddress: 'Street 310, BKK1',
      customerAddress: 'Toul Kork, St 289',
      orderStatus: 'preparing',
      deliveryStatus: 'offer_sent',
      driverFeeKhr: 3000,
      driverFeeUsd: 0.75,
      totalKhr: 19000,
      totalUsd: 4.75,
      createdAt: '5 min ago'
    }
  ]);

  const [pendingDrivers, setPendingDrivers] = useState<PendingDriver[]>([
    {
      id: 'drv-req-1',
      name: 'គង់ វីរៈ (Kong Virak)',
      phone: '+855 12 778 899',
      vehicleType: 'Honda Dream 125',
      plateNumber: '1KM-4819',
      appliedAt: '2h ago',
      documents: {
        nationalId: 'ID-010293847',
        driverLicense: 'DL-KH-2026-99',
        vehicleRegistration: 'VR-PP-4819'
      }
    }
  ]);

  const [availableDrivers] = useState([
    { id: 'd-1', name: 'Sokha (#DRV-102)', phone: '+855 98 112 233', distance: '0.6 km from shop' },
    { id: 'd-2', name: 'Dara (#DRV-108)', phone: '+855 11 445 566', distance: '1.2 km from shop' }
  ]);

  const [selectedDriver, setSelectedDriver] = useState<string>(availableDrivers[0]?.id || '');

  const handleManualDispatch = (jobId: string) => {
    alert(lang === 'km' 
      ? `បានចាត់តាំងអ្នកដឹកជញ្ជូនដោយជោគជ័យ ដោយ ${currentAdmin === 'founder_1' ? 'Founder 1' : 'Founder 2'}` 
      : `Driver assigned successfully by ${currentAdmin === 'founder_1' ? 'Founder 1' : 'Founder 2'}`);
    setDispatchQueue(prev => prev.filter(j => j.id !== jobId));
  };

  const handleApproveDriver = (driverId: string) => {
    alert(lang === 'km' ? 'បានអនុម័តគណនីអ្នកដឹកជញ្ជូនរួចរាល់' : 'Driver account verified and approved.');
    setPendingDrivers(prev => prev.filter(d => d.id !== driverId));
  };

  return (
    <div className="min-h-screen bg-white flex flex-col text-angkor-dark font-sans">
      {/* Top Header */}
      <header className="bg-white border-b border-angkor-border sticky top-0 z-30">
        <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 h-16 flex items-center justify-between">
          <div className="flex items-center gap-3">
            <img 
              src="/angkor_logo.jpg" 
              alt="ANGKOR" 
              className="w-8 h-8 rounded-lg object-cover border border-angkor-border"
            />
            <div>
              <div className="flex items-center gap-2">
                <span className="font-semibold text-sm tracking-tight text-angkor-dark">
                  ANGKOR
                </span>
                <span className="text-angkor-gray text-xs">•</span>
                <h1 className="font-medium text-sm text-angkor-dark">
                  Super Admin
                </h1>
                <span className="px-2 py-0.5 rounded text-[11px] font-medium bg-angkor-pale-green text-angkor-dark">
                  Founder Access
                </span>
              </div>
              <p className="text-[11px] text-angkor-gray">
                Central Operations & Governance
              </p>
            </div>
          </div>

          <div className="flex items-center gap-3">
            {/* Founder Switcher */}
            <div className="flex items-center gap-1 bg-angkor-light-gray p-0.5 rounded-lg text-xs font-medium">
              <span className="text-angkor-gray pl-2 pr-1 flex items-center gap-1">
                <Lock className="w-3 h-3" />
              </span>
              <button 
                onClick={() => setCurrentAdmin('founder_1')}
                className={`px-2.5 py-1 rounded-md transition ${
                  currentAdmin === 'founder_1' ? 'bg-white text-angkor-dark shadow-sm' : 'text-angkor-gray'
                }`}
              >
                Founder 1 (Tech)
              </button>
              <button 
                onClick={() => setCurrentAdmin('founder_2')}
                className={`px-2.5 py-1 rounded-md transition ${
                  currentAdmin === 'founder_2' ? 'bg-white text-angkor-dark shadow-sm' : 'text-angkor-gray'
                }`}
              >
                Founder 2 (Ops)
              </button>
            </div>

            {/* Language Switcher */}
            <div className="flex bg-angkor-light-gray p-0.5 rounded-lg text-xs font-medium">
              <button 
                onClick={() => setLang('km')}
                className={`px-2.5 py-1 rounded-md transition ${lang === 'km' ? 'bg-white text-angkor-dark shadow-sm' : 'text-angkor-gray'}`}
              >
                ខ្មែរ
              </button>
              <button 
                onClick={() => setLang('en')}
                className={`px-2.5 py-1 rounded-md transition ${lang === 'en' ? 'bg-white text-angkor-dark shadow-sm' : 'text-angkor-gray'}`}
              >
                EN
              </button>
            </div>
          </div>
        </div>
      </header>

      {/* Main Workspace */}
      <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6 w-full flex-1 flex flex-col md:flex-row gap-8">
        {/* Navigation Sidebar */}
        <nav className="w-full md:w-56 shrink-0 space-y-1">
          <button 
            onClick={() => setActiveTab('overview')}
            className={`w-full flex items-center gap-2.5 px-3.5 py-2.5 rounded-xl text-sm font-medium transition ${
              activeTab === 'overview' ? 'bg-angkor-pale-green text-angkor-dark' : 'text-angkor-gray hover:text-angkor-dark hover:bg-angkor-light-gray'
            }`}
          >
            <Activity className="w-4 h-4" />
            <span>{lang === 'km' ? 'ទិដ្ឋភាពទូទៅ' : 'Platform Overview'}</span>
          </button>

          <button 
            onClick={() => setActiveTab('dispatch')}
            className={`w-full flex items-center justify-between px-3.5 py-2.5 rounded-xl text-sm font-medium transition ${
              activeTab === 'dispatch' ? 'bg-angkor-pale-green text-angkor-dark' : 'text-angkor-gray hover:text-angkor-dark hover:bg-angkor-light-gray'
            }`}
          >
            <div className="flex items-center gap-2.5">
              <Navigation className="w-4 h-4" />
              <span>{lang === 'km' ? 'ចាត់តាំងការងារ' : 'Live Dispatch'}</span>
            </div>
            {dispatchQueue.length > 0 && (
              <span className="px-2 py-0.5 rounded-full text-xs font-medium bg-angkor-dark text-white">
                {dispatchQueue.length}
              </span>
            )}
          </button>

          <button 
            onClick={() => setActiveTab('drivers')}
            className={`w-full flex items-center justify-between px-3.5 py-2.5 rounded-xl text-sm font-medium transition ${
              activeTab === 'drivers' ? 'bg-angkor-pale-green text-angkor-dark' : 'text-angkor-gray hover:text-angkor-dark hover:bg-angkor-light-gray'
            }`}
          >
            <div className="flex items-center gap-2.5">
              <Bike className="w-4 h-4" />
              <span>{lang === 'km' ? 'ផ្ទៀងផ្ទាត់អ្នកដឹក' : 'Driver Approval'}</span>
            </div>
            {pendingDrivers.length > 0 && (
              <span className="px-2 py-0.5 rounded-full text-xs font-medium bg-angkor-dark text-white">
                {pendingDrivers.length}
              </span>
            )}
          </button>

          <button 
            onClick={() => setActiveTab('merchants')}
            className={`w-full flex items-center gap-2.5 px-3.5 py-2.5 rounded-xl text-sm font-medium transition ${
              activeTab === 'merchants' ? 'bg-angkor-pale-green text-angkor-dark' : 'text-angkor-gray hover:text-angkor-dark hover:bg-angkor-light-gray'
            }`}
          >
            <Store className="w-4 h-4" />
            <span>{lang === 'km' ? 'ហាងដៃគូ' : 'Merchants'}</span>
          </button>

          <button 
            onClick={() => setActiveTab('audit')}
            className={`w-full flex items-center gap-2.5 px-3.5 py-2.5 rounded-xl text-sm font-medium transition ${
              activeTab === 'audit' ? 'bg-angkor-pale-green text-angkor-dark' : 'text-angkor-gray hover:text-angkor-dark hover:bg-angkor-light-gray'
            }`}
          >
            <FileText className="w-4 h-4" />
            <span>{lang === 'km' ? 'សវនកម្ម' : 'Audit Logs'}</span>
          </button>

          <div className="pt-8 text-xs text-angkor-gray space-y-1">
            <p className="font-medium text-angkor-dark">Pilot Model: $0 Platform Fee</p>
            <p className="leading-relaxed">Peer-to-peer settlement verified.</p>
          </div>
        </nav>

        {/* Content Area */}
        <main className="flex-1 space-y-6">
          {activeTab === 'dispatch' && (
            <div className="space-y-4">
              <div className="flex justify-between items-center">
                <h2 className="font-semibold text-lg text-angkor-dark">
                  {lang === 'km' ? 'ជួររង់ចាំបញ្ជូនអ្នកដឹកជញ្ជូន' : 'Order Dispatch Queue'}
                </h2>
                <span className="text-xs text-angkor-gray">
                  {dispatchQueue.length} {lang === 'km' ? 'ការកុម្ម៉ង់រង់ចាំ' : 'orders awaiting driver'}
                </span>
              </div>

              {dispatchQueue.length === 0 ? (
                <p className="text-xs text-angkor-gray py-8 text-center border border-angkor-border rounded-xl">
                  {lang === 'km' ? 'គ្មានការកុម្ម៉ង់រង់ចាំចាត់តាំងឡើយ' : 'No orders awaiting dispatch.'}
                </p>
              ) : (
                <div className="space-y-3">
                  {dispatchQueue.map(job => (
                    <div key={job.id} className="p-4 rounded-xl border border-angkor-border bg-white flex flex-col md:flex-row justify-between items-start md:items-center gap-4">
                      <div className="space-y-1 text-xs">
                        <div className="flex items-center gap-2">
                          <span className="font-mono font-medium text-angkor-dark">{job.orderNumber}</span>
                          <span className="px-2 py-0.5 rounded text-[11px] font-medium bg-angkor-pale-green text-angkor-dark">
                            {job.orderStatus}
                          </span>
                          <span className="text-angkor-gray">• {job.createdAt}</span>
                        </div>
                        <p className="text-angkor-dark">
                          <strong>Shop:</strong> {job.merchantName} ({job.merchantAddress})
                        </p>
                        <p className="text-angkor-gray">
                          <strong>To:</strong> {job.customerAddress}
                        </p>
                        <p className="text-angkor-dark font-medium">
                          Driver Fee: {job.driverFeeKhr.toLocaleString()} ៛ (${job.driverFeeUsd.toFixed(2)})
                        </p>
                      </div>

                      <div className="flex items-center gap-2 w-full md:w-auto">
                        <select 
                          value={selectedDriver} 
                          onChange={(e) => setSelectedDriver(e.target.value)}
                          className="px-3 py-2 bg-angkor-light-gray border border-angkor-border rounded-lg text-xs font-medium text-angkor-dark"
                        >
                          {availableDrivers.map(d => (
                            <option key={d.id} value={d.id}>
                              {d.name} ({d.distance})
                            </option>
                          ))}
                        </select>
                        <button 
                          onClick={() => handleManualDispatch(job.id)}
                          className="px-4 py-2 bg-angkor-dark hover:bg-black text-white rounded-lg text-xs font-medium transition flex items-center gap-1.5"
                        >
                          <Send className="w-3.5 h-3.5" />
                          <span>{lang === 'km' ? 'ចាត់តាំង' : 'Assign'}</span>
                        </button>
                      </div>
                    </div>
                  ))}
                </div>
              )}
            </div>
          )}

          {activeTab === 'drivers' && (
            <div className="space-y-4">
              <h2 className="font-semibold text-lg text-angkor-dark">
                {lang === 'km' ? 'ផ្ទៀងផ្ទាត់ និងអនុម័តអ្នកដឹកជញ្ជូន' : 'Driver Document Verification Queue'}
              </h2>
              <p className="text-xs text-angkor-gray">
                Verify National ID, Driver License, and Vehicle Registration before account activation.
              </p>

              {pendingDrivers.map(driver => (
                <div key={driver.id} className="p-4 rounded-xl border border-angkor-border space-y-3 text-xs">
                  <div className="flex justify-between items-start">
                    <div>
                      <h4 className="font-medium text-sm text-angkor-dark">{driver.name}</h4>
                      <p className="text-angkor-gray">{driver.phone} • {driver.vehicleType} ({driver.plateNumber})</p>
                    </div>
                    <span className="text-angkor-gray">{driver.appliedAt}</span>
                  </div>

                  <div className="grid grid-cols-3 gap-2">
                    <div className="p-2.5 bg-angkor-light-gray rounded-lg">
                      <span className="text-[11px] text-angkor-gray block">National ID</span>
                      <strong className="text-angkor-dark font-medium">{driver.documents.nationalId}</strong>
                    </div>
                    <div className="p-2.5 bg-angkor-light-gray rounded-lg">
                      <span className="text-[11px] text-angkor-gray block">Driver License</span>
                      <strong className="text-angkor-dark font-medium">{driver.documents.driverLicense}</strong>
                    </div>
                    <div className="p-2.5 bg-angkor-light-gray rounded-lg">
                      <span className="text-[11px] text-angkor-gray block">Vehicle Registration</span>
                      <strong className="text-angkor-dark font-medium">{driver.documents.vehicleRegistration}</strong>
                    </div>
                  </div>

                  <div className="flex justify-end gap-2 pt-2">
                    <button className="px-3.5 py-1.5 bg-angkor-light-gray text-angkor-dark rounded-lg text-xs font-medium hover:bg-gray-200 flex items-center gap-1">
                      <X className="w-3.5 h-3.5" />
                      <span>{lang === 'km' ? 'បដិសេធ' : 'Decline'}</span>
                    </button>
                    <button 
                      onClick={() => handleApproveDriver(driver.id)}
                      className="px-4 py-1.5 bg-angkor-dark hover:bg-black text-white rounded-lg text-xs font-medium flex items-center gap-1"
                    >
                      <Check className="w-3.5 h-3.5" />
                      <span>{lang === 'km' ? 'អនុម័តគណនី' : 'Approve'}</span>
                    </button>
                  </div>
                </div>
              ))}
            </div>
          )}

          {activeTab === 'overview' && (
            <div className="grid grid-cols-2 md:grid-cols-4 gap-4">
              <div className="p-4 rounded-xl border border-angkor-border">
                <span className="text-xs text-angkor-gray font-medium">Active Stores</span>
                <p className="text-2xl font-semibold text-angkor-dark mt-1">42</p>
              </div>
              <div className="p-4 rounded-xl border border-angkor-border">
                <span className="text-xs text-angkor-gray font-medium">Online Drivers</span>
                <p className="text-2xl font-semibold text-angkor-dark mt-1">18</p>
              </div>
              <div className="p-4 rounded-xl border border-angkor-border">
                <span className="text-xs text-angkor-gray font-medium">Completed Orders</span>
                <p className="text-2xl font-semibold text-angkor-dark mt-1">1,248</p>
              </div>
              <div className="p-4 rounded-xl border border-angkor-border">
                <span className="text-xs text-angkor-gray font-medium">Platform Fee</span>
                <p className="text-2xl font-semibold text-angkor-dark mt-1">$0.00 (0%)</p>
              </div>
            </div>
          )}

          {activeTab === 'audit' && (
            <div className="space-y-3">
              <h2 className="font-semibold text-lg text-angkor-dark">
                {lang === 'km' ? 'កំណត់ត្រាសវនកម្ម' : 'Administrative Audit Trail'}
              </h2>
              <div className="space-y-2 text-xs">
                <div className="p-3 bg-angkor-light-gray rounded-lg flex justify-between items-center">
                  <div>
                    <span className="font-medium text-angkor-dark">[Founder 1]</span>
                    <span className="text-angkor-gray ml-2">Manually assigned Order #ORD-20261108-9908 to Sokha (#DRV-102)</span>
                  </div>
                  <span className="text-angkor-gray">10:14 AM</span>
                </div>
                <div className="p-3 bg-angkor-light-gray rounded-lg flex justify-between items-center">
                  <div>
                    <span className="font-medium text-angkor-dark">[Founder 2]</span>
                    <span className="text-angkor-gray ml-2">Verified Merchant: គុយទាវភ្នំពេញ សាខាបឹងកេងកង</span>
                  </div>
                  <span className="text-angkor-gray">09:45 AM</span>
                </div>
              </div>
            </div>
          )}
        </main>
      </div>
    </div>
  );
}
