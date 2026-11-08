import { useState } from 'react';
import { 
  ShieldCheck, 
  Store, 
  Bike, 
  FileText, 
  Send, 
  Activity, 
  Navigation,
  Lock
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

  // Dispatch queue state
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
      createdAt: '5 នាទីមុន'
    }
  ]);

  // Pending Driver verification queue
  const [pendingDrivers, setPendingDrivers] = useState<PendingDriver[]>([
    {
      id: 'drv-req-1',
      name: 'គង់ វីរៈ (Kong Virak)',
      phone: '+855 12 778 899',
      vehicleType: 'Honda Dream 125',
      plateNumber: '1KM-4819',
      appliedAt: '2 ម៉ោងមុន',
      documents: {
        nationalId: 'ID-010293847',
        driverLicense: 'DL-KH-2026-99',
        vehicleRegistration: 'VR-PP-4819'
      }
    }
  ]);

  const [availableDrivers] = useState([
    { id: 'd-1', name: 'សុខា (Sokha)', phone: '+855 98 112 233', distance: '0.6 គ.ម ពីហាង' },
    { id: 'd-2', name: 'ចាន់ដារ៉ា (Dara)', phone: '+855 11 445 566', distance: '1.2 គ.ម ពីហាង' }
  ]);

  const [selectedDriver, setSelectedDriver] = useState<string>(availableDrivers[0]?.id || '');

  const handleManualDispatch = (jobId: string) => {
    alert(lang === 'km' 
      ? `បានចាត់តាំងអ្នកដឹកជញ្ជូនដោយជោគជ័យ ដោយ ${currentAdmin === 'founder_1' ? 'Founder 1' : 'Founder 2'}` 
      : `Driver dispatched successfully by ${currentAdmin === 'founder_1' ? 'Founder 1' : 'Founder 2'}`);
    setDispatchQueue(prev => prev.filter(j => j.id !== jobId));
  };

  const handleApproveDriver = (driverId: string) => {
    alert(lang === 'km' ? 'បានអនុម័តគណនីអ្នកដឹកជញ្ជូនរួចរាល់' : 'Driver account verified and approved.');
    setPendingDrivers(prev => prev.filter(d => d.id !== driverId));
  };

  return (
    <div className="min-h-screen bg-gray-50 flex flex-col text-gray-900 font-sans">
      {/* Top Header */}
      <header className="bg-white border-b border-gray-200 sticky top-0 z-30 shadow-sm">
        <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 h-16 flex items-center justify-between">
          <div className="flex items-center gap-3">
            <div className="w-10 h-10 rounded-xl bg-gray-900 flex items-center justify-center text-white font-bold text-lg shadow-sm">
              ⚡
            </div>
            <div>
              <div className="flex items-center gap-2">
                <h1 className="font-heading font-bold text-lg text-gray-900 leading-tight">
                  Super Admin Dispatch & Governance
                </h1>
                <span className="px-2 py-0.5 rounded-full text-xs font-bold bg-purple-100 text-purple-800 border border-purple-200">
                  Founder Access
                </span>
              </div>
              <p className="text-xs text-gray-500">
                Cambodia Super App • Central Operations
              </p>
            </div>
          </div>

          <div className="flex items-center gap-4">
            {/* Founder Switcher */}
            <div className="flex items-center gap-2 bg-gray-100 p-1 rounded-xl text-xs font-semibold">
              <span className="text-gray-500 pl-2 flex items-center gap-1">
                <Lock className="w-3.5 h-3.5" /> Founder:
              </span>
              <button 
                onClick={() => setCurrentAdmin('founder_1')}
                className={`px-3 py-1.5 rounded-lg transition ${
                  currentAdmin === 'founder_1' ? 'bg-purple-700 text-white shadow-sm' : 'text-gray-700'
                }`}
              >
                Founder 1 (Tech)
              </button>
              <button 
                onClick={() => setCurrentAdmin('founder_2')}
                className={`px-3 py-1.5 rounded-lg transition ${
                  currentAdmin === 'founder_2' ? 'bg-purple-700 text-white shadow-sm' : 'text-gray-700'
                }`}
              >
                Founder 2 (Ops)
              </button>
            </div>

            {/* Language Switcher */}
            <div className="flex bg-gray-100 p-1 rounded-lg text-xs font-semibold">
              <button 
                onClick={() => setLang('km')}
                className={`px-2.5 py-1 rounded-md transition ${lang === 'km' ? 'bg-brand-700 text-white' : 'text-gray-600'}`}
              >
                ខ្មែរ
              </button>
              <button 
                onClick={() => setLang('en')}
                className={`px-2.5 py-1 rounded-md transition ${lang === 'en' ? 'bg-brand-700 text-white' : 'text-gray-600'}`}
              >
                EN
              </button>
            </div>
          </div>
        </div>
      </header>

      {/* Main Container */}
      <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6 w-full flex-1 flex flex-col md:flex-row gap-6">
        {/* Navigation Sidebar */}
        <nav className="w-full md:w-60 shrink-0 space-y-1">
          <button 
            onClick={() => setActiveTab('overview')}
            className={`w-full flex items-center gap-2.5 px-3.5 py-2.5 rounded-xl text-sm font-semibold transition ${
              activeTab === 'overview' ? 'bg-gray-900 text-white shadow-sm' : 'text-gray-700 hover:bg-gray-100'
            }`}
          >
            <Activity className="w-4 h-4" />
            <span>{lang === 'km' ? 'ទិដ្ឋភាពទូទៅ' : 'Platform Overview'}</span>
          </button>

          <button 
            onClick={() => setActiveTab('dispatch')}
            className={`w-full flex items-center justify-between px-3.5 py-2.5 rounded-xl text-sm font-semibold transition ${
              activeTab === 'dispatch' ? 'bg-gray-900 text-white shadow-sm' : 'text-gray-700 hover:bg-gray-100'
            }`}
          >
            <div className="flex items-center gap-2.5">
              <Navigation className="w-4 h-4" />
              <span>{lang === 'km' ? 'បញ្ជូនអ្នកដឹក (Dispatch)' : 'Live Dispatch'}</span>
            </div>
            {dispatchQueue.length > 0 && (
              <span className="px-2 py-0.5 rounded-full text-xs font-bold bg-amber-500 text-white">
                {dispatchQueue.length}
              </span>
            )}
          </button>

          <button 
            onClick={() => setActiveTab('drivers')}
            className={`w-full flex items-center justify-between px-3.5 py-2.5 rounded-xl text-sm font-semibold transition ${
              activeTab === 'drivers' ? 'bg-gray-900 text-white shadow-sm' : 'text-gray-700 hover:bg-gray-100'
            }`}
          >
            <div className="flex items-center gap-2.5">
              <Bike className="w-4 h-4" />
              <span>{lang === 'km' ? 'ផ្ទៀងផ្ទាត់អ្នកដឹក' : 'Driver Approval'}</span>
            </div>
            {pendingDrivers.length > 0 && (
              <span className="px-2 py-0.5 rounded-full text-xs font-bold bg-red-500 text-white">
                {pendingDrivers.length}
              </span>
            )}
          </button>

          <button 
            onClick={() => setActiveTab('merchants')}
            className={`w-full flex items-center gap-2.5 px-3.5 py-2.5 rounded-xl text-sm font-semibold transition ${
              activeTab === 'merchants' ? 'bg-gray-900 text-white shadow-sm' : 'text-gray-700 hover:bg-gray-100'
            }`}
          >
            <Store className="w-4 h-4" />
            <span>{lang === 'km' ? 'ហាងដៃគូ' : 'Merchants List'}</span>
          </button>

          <button 
            onClick={() => setActiveTab('audit')}
            className={`w-full flex items-center gap-2.5 px-3.5 py-2.5 rounded-xl text-sm font-semibold transition ${
              activeTab === 'audit' ? 'bg-gray-900 text-white shadow-sm' : 'text-gray-700 hover:bg-gray-100'
            }`}
          >
            <FileText className="w-4 h-4" />
            <span>{lang === 'km' ? 'កំណត់ហេតុសវនកម្ម' : 'Audit Logs'}</span>
          </button>

          {/* Zero Fee Pilot Card */}
          <div className="mt-8 p-3.5 bg-purple-50 border border-purple-100 rounded-2xl text-xs space-y-1.5">
            <div className="flex items-center gap-1.5 text-purple-900 font-bold">
              <ShieldCheck className="w-4 h-4 text-purple-700" />
              <span>Pilot Commission: $0</span>
            </div>
            <p className="text-gray-600 leading-relaxed text-[11px]">
              Platform takes 0% cut. All payments peer-to-peer to build trust during early adoption.
            </p>
          </div>
        </nav>

        {/* Content Panel */}
        <main className="flex-1 space-y-6">
          {activeTab === 'dispatch' && (
            <div className="space-y-4">
              <div className="bg-white border border-gray-200 rounded-2xl p-5 shadow-sm space-y-3">
                <div className="flex items-center justify-between pb-3 border-b border-gray-100">
                  <h2 className="font-heading font-bold text-base text-gray-900">
                    {lang === 'km' ? 'ជួររង់ចាំបញ្ជូនអ្នកដឹកជញ្ជូន (Dispatch Board)' : 'Order Dispatch Queue'}
                  </h2>
                  <span className="text-xs text-gray-500 font-medium">
                    {dispatchQueue.length} {lang === 'km' ? 'ការកុម្ម៉ង់ត្រូវចាត់តាំង' : 'orders awaiting driver'}
                  </span>
                </div>

                {dispatchQueue.length === 0 ? (
                  <p className="text-xs text-gray-500 py-6 text-center">
                    {lang === 'km' ? 'គ្មានការកុម្ម៉ង់រង់ចាំចាត់តាំងឡើយ' : 'No orders awaiting dispatch.'}
                  </p>
                ) : (
                  <div className="space-y-3">
                    {dispatchQueue.map(job => (
                      <div key={job.id} className="p-4 rounded-xl border border-gray-200 bg-gray-50 flex flex-col md:flex-row justify-between items-start md:items-center gap-4">
                        <div className="space-y-1">
                          <div className="flex items-center gap-2">
                            <span className="font-mono font-bold text-sm text-gray-900">{job.orderNumber}</span>
                            <span className="px-2 py-0.5 rounded text-[11px] font-bold bg-teal-100 text-brand-800">
                              {job.orderStatus}
                            </span>
                            <span className="text-xs text-gray-500">• {job.createdAt}</span>
                          </div>
                          <p className="text-xs text-gray-800">
                            <strong>ហាង:</strong> {job.merchantName} ({job.merchantAddress})
                          </p>
                          <p className="text-xs text-gray-600">
                            <strong>ទៅកាន់:</strong> {job.customerAddress}
                          </p>
                          <p className="text-xs text-brand-800 font-bold">
                            ថ្លៃដឹកជញ្ជូនអ្នកដឹក: {job.driverFeeKhr.toLocaleString()} ៛ (${job.driverFeeUsd.toFixed(2)})
                          </p>
                        </div>

                        {/* Dispatch Control */}
                        <div className="flex items-center gap-2 w-full md:w-auto">
                          <select 
                            value={selectedDriver} 
                            onChange={(e) => setSelectedDriver(e.target.value)}
                            className="px-3 py-2 bg-white border border-gray-300 rounded-xl text-xs font-medium"
                          >
                            {availableDrivers.map(d => (
                              <option key={d.id} value={d.id}>
                                {d.name} ({d.distance})
                              </option>
                            ))}
                          </select>
                          <button 
                            onClick={() => handleManualDispatch(job.id)}
                            className="px-4 py-2 bg-purple-700 hover:bg-purple-800 text-white rounded-xl text-xs font-bold transition flex items-center gap-1.5 shadow-sm"
                          >
                            <Send className="w-3.5 h-3.5" />
                            <span>{lang === 'km' ? 'ចាត់តាំងភ្លាម' : 'Assign Driver'}</span>
                          </button>
                        </div>
                      </div>
                    ))}
                  </div>
                )}
              </div>
            </div>
          )}

          {activeTab === 'drivers' && (
            <div className="bg-white border border-gray-200 rounded-2xl p-5 shadow-sm space-y-4">
              <h2 className="font-heading font-bold text-base text-gray-900">
                {lang === 'km' ? 'ផ្ទៀងផ្ទាត់ និងអនុម័តអ្នកដឹកជញ្ជូនថ្មី' : 'Driver Verification Queue'}
              </h2>
              <p className="text-xs text-gray-500">
                {lang === 'km' ? 'ពិនិត្យឯកសារអត្តសញ្ញាណប័ណ្ណ ប័ណ្ណបើកបរ និងប័ណ្ណសម្គាល់យានយន្ត' : 'Review ID, driver license, and vehicle registration before approving.'}
              </p>

              {pendingDrivers.map(driver => (
                <div key={driver.id} className="p-4 rounded-xl border border-gray-200 bg-gray-50 space-y-3">
                  <div className="flex justify-between items-start">
                    <div>
                      <h4 className="font-bold text-sm text-gray-900">{driver.name}</h4>
                      <p className="text-xs text-gray-500">{driver.phone} • {driver.vehicleType} ({driver.plateNumber})</p>
                    </div>
                    <span className="text-xs text-gray-500">{driver.appliedAt}</span>
                  </div>

                  {/* Documents Verified */}
                  <div className="grid grid-cols-3 gap-2 text-xs">
                    <div className="p-2 bg-white rounded-lg border border-gray-200 text-center">
                      <span className="text-[10px] text-gray-500 block">National ID</span>
                      <strong className="text-gray-800">{driver.documents.nationalId}</strong>
                    </div>
                    <div className="p-2 bg-white rounded-lg border border-gray-200 text-center">
                      <span className="text-[10px] text-gray-500 block">Driver License</span>
                      <strong className="text-gray-800">{driver.documents.driverLicense}</strong>
                    </div>
                    <div className="p-2 bg-white rounded-lg border border-gray-200 text-center">
                      <span className="text-[10px] text-gray-500 block">Vehicle Reg</span>
                      <strong className="text-gray-800">{driver.documents.vehicleRegistration}</strong>
                    </div>
                  </div>

                  <div className="flex justify-end gap-2 pt-2">
                    <button className="px-3 py-1.5 bg-white border border-red-300 text-red-600 rounded-lg text-xs font-bold hover:bg-red-50">
                      {lang === 'km' ? 'បដិសេធ' : 'Reject'}
                    </button>
                    <button 
                      onClick={() => handleApproveDriver(driver.id)}
                      className="px-4 py-1.5 bg-emerald-700 hover:bg-emerald-800 text-white rounded-lg text-xs font-bold shadow-sm"
                    >
                      {lang === 'km' ? 'អនុម័តគណនី (Approve)' : 'Approve Driver'}
                    </button>
                  </div>
                </div>
              ))}
            </div>
          )}

          {activeTab === 'overview' && (
            <div className="space-y-4">
              <div className="grid grid-cols-2 md:grid-cols-4 gap-4">
                <div className="bg-white border border-gray-200 rounded-2xl p-4 shadow-sm">
                  <span className="text-xs text-gray-500 font-medium">{lang === 'km' ? 'ហាងសកម្ម' : 'Active Stores'}</span>
                  <p className="text-2xl font-bold text-gray-900 mt-1">42</p>
                </div>
                <div className="bg-white border border-gray-200 rounded-2xl p-4 shadow-sm">
                  <span className="text-xs text-gray-500 font-medium">{lang === 'km' ? 'អ្នកដឹកកំពុងដំណើរការ' : 'Online Drivers'}</span>
                  <p className="text-2xl font-bold text-brand-700 mt-1">18</p>
                </div>
                <div className="bg-white border border-gray-200 rounded-2xl p-4 shadow-sm">
                  <span className="text-xs text-gray-500 font-medium">{lang === 'km' ? 'ការកុម្ម៉ង់សរុប' : 'Total Orders'}</span>
                  <p className="text-2xl font-bold text-purple-700 mt-1">1,248</p>
                </div>
                <div className="bg-white border border-gray-200 rounded-2xl p-4 shadow-sm">
                  <span className="text-xs text-gray-500 font-medium">{lang === 'km' ? 'កម្រៃសេវាវេទិកា' : 'Platform Cut'}</span>
                  <p className="text-2xl font-bold text-emerald-700 mt-1">$0.00 (0%)</p>
                </div>
              </div>
            </div>
          )}

          {activeTab === 'audit' && (
            <div className="bg-white border border-gray-200 rounded-2xl p-5 shadow-sm space-y-3">
              <h2 className="font-heading font-bold text-base text-gray-900">
                {lang === 'km' ? 'កំណត់ត្រាសកម្មភាពស្ថាបនិក (Audit Trail)' : 'Founder Audit Logs'}
              </h2>
              <div className="space-y-2 text-xs">
                <div className="p-3 bg-gray-50 rounded-xl border border-gray-100 flex justify-between items-center">
                  <div>
                    <span className="font-bold text-purple-800">[Founder 1]</span>
                    <span className="text-gray-700 ml-2">Manually dispatched Order #ORD-20261108-9908 to Sokha (#DRV-102)</span>
                  </div>
                  <span className="text-gray-400">10:14 AM</span>
                </div>
                <div className="p-3 bg-gray-50 rounded-xl border border-gray-100 flex justify-between items-center">
                  <div>
                    <span className="font-bold text-purple-800">[Founder 2]</span>
                    <span className="text-gray-700 ml-2">Verified and activated Merchant: គុយទាវភ្នំពេញ សាខាបឹងកេងកង</span>
                  </div>
                  <span className="text-gray-400">09:45 AM</span>
                </div>
              </div>
            </div>
          )}
        </main>
      </div>
    </div>
  );
}

