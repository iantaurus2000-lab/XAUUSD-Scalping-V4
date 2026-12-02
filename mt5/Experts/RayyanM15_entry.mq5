#property strict
#include <Trade/Trade.mqh>
CTrade trade;
CTrade powerTrade; // isolated order manager: legacy CTrade state/magic remains untouched
#define RAYYAN_MAGIC 4104407

input string GatewayUrl="";
input string AllowedSymbol="XAUUSDm";
input bool DemoOnly=true;
// Standalone test mode: trades directly from MT5 ticks and never calls the APK Gateway.
input bool StandaloneD1Mode=true;
input string StandaloneSymbol="";
input double StandaloneLot=0.01;
input double StandalonePipSize=0.10; // XAUUSDm 2-digit: 1 PIP = 0.10 price = 10 points.
input double PowerfullStopLossPips=0.0; // Fixed POWERFULL SL distance in PIP; zero blocks new entries.
input bool EnableEAReports=true; // ON/OFF: HTML, CSV and entry-candle screenshot reports only.
input int StandaloneMaxLayers=5; // configurable 1..5; A6 default allows five layers
input bool EnablePowerfullExtremeOpenEntry=true; // ON/OFF for the replacement live M5 Open-to-extreme market-entry module.
input int PowerfullMinExtremeDistancePoints=1000; // Activate live extreme weakening trail only after M5 Open-to-extreme distance reaches this many broker points.
input int PowerfullWeakeningMinTicks=1; // Minimum adaptive pullback confirmation: one tradable tick.
input int PowerfullWeakeningMaxTicks=4; // Adaptive weakening is capped at four tradable ticks.
input double PowerfullWeakeningRangePercent=0.25; // Adaptive pullback uses one quarter of the former 1.0% live-M5-range setting.
// POWERFULL final: no time-based entry warm-up.
input int PollSeconds=1;
// After TP1 is reached, close on a confirmed M1 reversal before TP2.
input bool EnableTP2RetraceProtection=true;
input double TP1FallbackRiskMultiple=2.0;


string lastId="";
string trackedOrderId="";
string pendingAckId="";
string pendingAckResult="";
string pendingAckDetail="";
datetime lastDiag=0;
datetime powerLastDiag=0;
uint quoteDiagAtMs[3];
string quoteDiagState[3];
// Last successfully delivered quote snapshot per symbol. Only changed ticks are sent.
long quoteLastPublishedTickMs[3];
double quoteLastPublishedBid[3], quoteLastPublishedAsk[3];
uint lastQuotePublishAttemptMs=0;
void manageTP2RetraceProtection();
void updateChartCountdown();
void uploadChartSnapshot();
void publishNativeChartBars();
void updateHarmonicOverlay();
void clearHarmonicOverlay();
bool appendBarsForTimeframe(string symbol,ENUM_TIMEFRAMES tf,string tfName,int count,string &batch);
void publishBarsForTimeframe(string symbol,ENUM_TIMEFRAMES tf,string tfName,int count);
string chartTimeframeName(ENUM_TIMEFRAMES tf);
uint lastNativeBarsTick=0;
uint lastScreenshotTick=0;

// Native chart layers are managed by this same EA; no second EA is needed.
input int SRLookbackBars=80;
input int FiboLookbackBars=60;
input bool EnableHarmonicOverlay=true; // Visual-only; never participates in trade decisions.
input int HarmonicLookbackBars=260;
input int HarmonicPivotDepth=3;
input double HarmonicRatioTolerance=0.12;
int hEma50=INVALID_HANDLE, hEma200=INVALID_HANDLE;
// Fail closed: no strategy means no technical indicators on the MT5 chart.
bool onEma50=false, onEma200=false, onSR=false, onFibo=false;
string indicatorStrategy="OFF";
string lastIndicatorCommandId="";
datetime lastIndicatorBar=0, lastIndicatorDiag=0;
#define RAYYAN_EMA_DRAW_BARS 140

input bool PowerfullCloseBeforeWeekend=true;
input int PowerfullFridayCloseHour=21;   // Broker server time.
input int PowerfullFridayCloseMinute=30;
#define POWERFULL_MAGIC 4104451
#define POWERFULL_MODE_TREND_HOLD 1
#define POWERFULL_MODE_LOSS_RESCUE 2
#define POWERFULL_HISTORY_LIMIT 105120
#define POWERFULL_M15_RESCUE_EXTREME_POINTS 7000.0
#define POWERFULL_TP2_TRAIL_PRICE_DISTANCE 1.50
#define POWERFULL_CONFIG_TIMEOUT_MS 300
#define POWERFULL_STATUS_TIMEOUT_MS 100
#define POWERFULL_GATEWAY_MIN_GAP_MS 500
#define POWERFULL_STATUS_INTERVAL_MS 2000
#define POWERFULL_REPLAN_MAX 2

string powerSymbols[3]={"XAUUSDm","BTCUSDm","ETHUSDm"};
int powerAtrHandles[3]={INVALID_HANDLE,INVALID_HANDLE,INVALID_HANDLE};
struct PowerfullConfig {
   bool enabled;
   bool buyLimitEnabled;
   bool sellLimitEnabled;
   bool autoReforecast;
   bool quickProfitClose;
   bool crossCandleHold;
   double lot;
   double pipSize;
   double stopPips;
   double lotStep;
   int minDistancePoints;
   int deviationPoints;
   int slEntry1Points;
   int slEntry2Points;
   bool usePointStops;
   bool pendingLimitEnabled;
   int maxLayers;
   double maxPendingDistanceATR;
   int minHoldCandles;
   double reversalATRFactor;
   int minProfitLockPoints;
   string reason;
};
PowerfullConfig powerCfg[3];
datetime powerSeenBar[3];
datetime powerLastSeedBar[3];
uint powerLastModelAttemptMs[3];
uint powerModelBuiltAtMs[3];
uint powerLastSeedAttemptMs[3];
uint powerLastManageMs[3];
double powerMomentumLastSellHigh[3];
double powerMomentumLastBuyLow[3];
// Per-M15 candidate trails: each layer must confirm weakening from its own newest extreme.
datetime powerEntryTrailBar[3];
double powerEntryTrailBuyLow[3],powerEntryTrailSellHigh[3];
bool powerEntryTrailBuyArmed[3],powerEntryTrailSellArmed[3];
// Tick-volume relief is attached to its live extreme candidate until that candidate changes.
int powerEntryTrailBuyTVRelief[3],powerEntryTrailSellTVRelief[3];
// A6 tracks live Ask range separately because standard MT5 OHLC candles are Bid-based.
datetime powerD1FallbackBar[3];
double powerD1FallbackOpen[3],powerD1FallbackHigh[3],powerD1FallbackLow[3];
double powerD1AskHigh[3],powerD1AskLow[3];
// A12: live M5 candle distribution only. No completed-candle reference/history is used.
long powerD1LastCountedTickMs[3];
// Live M15 tick-volume impulse meter for M15 entry; current candle only, no prior-candle averages.
datetime powerD1VolumeBar[3];
long powerD1LastLiveVolume[3];
double powerD1LastTickRate[3];
long powerM15EntryLastTickMs[3];
// Successful-entry extremes persist within each M15 candle for subsequent layers.
uint powerStatsCalcMs[3];
int powerStatsWins[3];
int powerStatsLosses[3];
int powerStatsClosed[3];
datetime powerCachedH1Bar[3],powerCachedH4Bar[3];
int powerCachedH1Structure[3],powerCachedH4Structure[3];
uint powerDashboardStatsCalcMs[3];
datetime powerDashboardStatsSession[3];
int powerDashboardStatsEntries[3],powerDashboardStatsWins[3],powerDashboardStatsLosses[3];
double powerDashboardStatsProfit[3],powerDashboardStatsLoss[3];
uint powerLastCancelAttemptMs[3];
uint powerLastDistanceCancelAttemptMs[3];
uint powerConfigReceivedMs[3];
uint powerLastStatePublishMs[3];
uint powerLastConfigPollMs=0;
uint powerLastLegacyTimerMs=0;
uint powerLastGatewayRequestMs=0;
bool powerAllowGatewayCalls=false;
bool powerFastTickOnly=false;
int powerConfigRoundRobin=0;
int powerReplans[3];
bool powerModelGood[3];
int powerModelPercentile[3];
double powerModelPipSize[3];
bool powerReplacementPending[3];
bool powerCancelOnly[3];
int powerHistorySamples[3];
int powerHistoryDays[3];
double powerBaseRangePips[3];
double powerForecastRangePips[3];
double powerUpperShare[3];
double powerUpperWickPips[3];
double powerLowerWickPips[3];
double powerProjectedLow[3];
double powerProjectedHigh[3];
double powerLastBid[3];
double powerLastAsk[3];
long powerLastTickMs[3];
string powerLastStatus[3];
string powerLastDetail[3];
string powerSignalDetail[3];

void managePowerfullAllMarkets(bool pollConfig);
void managePowerfullSymbol(int index);
bool powerGatewayGet(string path,int &httpCode,string &body,string &diagnostic,int timeoutMs);
bool powerRefreshConfig(int index);
bool powerBuildModel(int index);
void powerProjectBounds(int index,double candleOpen);
void powerPublishState(int index,string status,string detail,datetime barTime);
int powerPendingCount(string symbol);
int powerPositionCount(string symbol);
bool powerCancelPendingForSymbol(string symbol);
bool powerCancelDistantPendings(int index,const MqlTick &tick);
bool powerHasPendingSide(string symbol,bool buySide);
bool powerPlacePendingSide(int index,bool buySide,datetime barTime,const MqlTick &tick,double target);
int powerConfirmedSwingStructure(string symbol,ENUM_TIMEFRAMES timeframe);
int powerCachedConsensusStructure(int index,string symbol);
int powerLiveCandleDirection(string symbol,ENUM_TIMEFRAMES timeframe);
void powerRecordTrendContext(ulong deal);
void powerManagePositions(int index,const MqlTick &tick,datetime barTime,double candleOpen,
                          bool candleJustChanged,bool hasPreviousTick,double previousBid,double previousAsk);
bool powerManageLossRescue(int index,const MqlTick &tick,bool hasPreviousTick,double previousBid,double previousAsk);
void powerUpdateTrailingTPChart();
void powerRefreshAnalysisReports();
void powerWriteAnalysisReport(string targetPath,datetime sessionStart=0);
void powerTryD1ExtremeEntry(int index,const MqlTick &tick,datetime barTime,
                             double candleOpen,double candleHigh,double candleLow,
                             double askHigh,double askLow,
                             bool hasPreviousTick,double previousBid,double previousAsk);
void powerClosedDealStats(string symbol,int &wins,int &losses,int &closed);
double powerAtrPrice(int index);
double powerProjectedNet(ulong ticket);
bool powerPriceForNetTarget(ulong ticket,double targetNet,double &targetPrice);
bool powerClosePosition(ulong ticket,string reason);
string powerShortSymbol(string symbol);
datetime powerOrderBarFromComment(string comment);
double powerRoundToTick(string symbol,double price);
bool powerConfigFresh(int index);
void powerDashboardRefresh(bool force=false);
void powerDashboardDelete();
void powerDashboardLabel(string name,string value,int x,int y,color clr,int size=9);
void powerDashboardStats(string symbol,int &entries,int &wins,int &losses,double &totalProfit,double &totalLoss);
bool powerHasPendingOnBar(string symbol,datetime barTime);



#define POWERFULL_REPORT_DIR "RAYYAN_REPORTS"
#define POWERFULL_ANALYSIS_FILE "RAYYAN_REPORTS\\RAYYAN_LOSS_ANALYSIS.html"
string powerSessionId="",powerSessionFolder="",powerLastSessionFolder="";
datetime powerSessionStart=0,powerSessionEnd=0;
bool powerSessionActive=false;
string powerExpertLogPath="";
long powerSessionSequence=0;
void powerExpertLog(string eventName,string details){
   if(!EnableEAReports||!powerSessionActive||powerSessionFolder=="")return;
   string path=powerSessionFolder+"\\RAYYAN_EXPERT_LIVE.txt";
   int h=FileOpen(path,FILE_READ|FILE_WRITE|FILE_TXT|FILE_ANSI|FILE_SHARE_READ|FILE_SHARE_WRITE);
   if(h==INVALID_HANDLE&&!FileIsExist(path))
      h=FileOpen(path,FILE_WRITE|FILE_TXT|FILE_ANSI|FILE_SHARE_READ|FILE_SHARE_WRITE);
   if(h==INVALID_HANDLE){
      Print("RAYYAN EXPERT LOG WRITE FAILED path=",path," error=",GetLastError());
      return;
   }
   FileSeek(h,0,SEEK_END);
   FileWriteString(h,TimeToString(TimeCurrent(),TIME_DATE|TIME_SECONDS)+" | "+eventName+" | "+details+"\r\n");
   FileFlush(h);
   FileClose(h);
}
string powerSessionStamp(datetime value){
   string stamp=TimeToString(value,TIME_DATE|TIME_MINUTES|TIME_SECONDS);
   StringReplace(stamp,".",""); StringReplace(stamp,":",""); StringReplace(stamp," ","_");
   return stamp;
}
string powerSessionFolderFromStart(datetime started,long sequence=0){
   string folder=POWERFULL_REPORT_DIR+"\\SESSION_"+powerSessionStamp(started);
   if(sequence>0)folder+="_"+(string)sequence;
   return folder;
}
string powerSessionFolderForPosition(ulong positionId){
   string key="PW_SID_"+(string)positionId;
   if(!GlobalVariableCheck(key))return "";
   string sequenceKey="PW_SID_SEQ_"+(string)positionId;
   long sequence=(GlobalVariableCheck(sequenceKey)?(long)GlobalVariableGet(sequenceKey):0);
   return powerSessionFolderFromStart((datetime)GlobalVariableGet(key),sequence);
}
string powerSessionPath(ulong positionId,string leaf){
   if(!EnableEAReports)return "";
   string folder=powerSessionFolderForPosition(positionId);
   if(folder=="")return "";
   FolderCreate(folder); FolderCreate(folder+"\\SCREENSHOTS");
   return folder+"\\"+leaf;
}
bool powerSessionDealSeen(ulong deal){
   return GlobalVariableCheck("PW_DEAL_"+(string)deal);
}
void powerSessionMarkDealSeen(ulong deal){
   if(deal>0)GlobalVariableSet("PW_DEAL_"+(string)deal,(double)TimeCurrent());
}
void powerSessionWriteOpenPositions(string folder){
   if(!EnableEAReports||folder=="")return;
   int h=FileOpen(folder+"\\OPEN_POSITIONS.csv",FILE_WRITE|FILE_CSV|FILE_ANSI,';');
   if(h==INVALID_HANDLE)return;
   FileWrite(h,"ticket","position_id","symbol","side","volume","open_price","sl","gross_floating","swap","projected_net","peak_net_tracked","peak_price","mode");
   for(int i=PositionsTotal()-1;i>=0;i--){
      ulong ticket=PositionGetTicket(i);
      if(ticket==0||!PositionSelectByTicket(ticket)||(long)PositionGetInteger(POSITION_MAGIC)!=POWERFULL_MAGIC)continue;
      ulong pid=(ulong)PositionGetInteger(POSITION_IDENTIFIER);
      string key="PW_SID_"+(string)pid;
      string sequenceKey="PW_SID_SEQ_"+(string)pid;
      long sequence=(GlobalVariableCheck(sequenceKey)?(long)GlobalVariableGet(sequenceKey):0);
      if(!GlobalVariableCheck(key)||powerSessionFolderFromStart((datetime)GlobalVariableGet(key),sequence)!=folder)continue;
      string symbol=PositionGetString(POSITION_SYMBOL);
      ENUM_POSITION_TYPE side=(ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
      int digits=(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS);
      string suffix=IntegerToString((long)ticket);
      string peakNetKey="PW_PEAK_NET_"+suffix,peakPriceKey="PW_PEAK_"+suffix,modeKey="PW_HMODE_"+suffix;
      double peakNet=(GlobalVariableCheck(peakNetKey)?GlobalVariableGet(peakNetKey):0.0);
      double peakPrice=(GlobalVariableCheck(peakPriceKey)?GlobalVariableGet(peakPriceKey):PositionGetDouble(POSITION_PRICE_OPEN));
      int mode=(GlobalVariableCheck(modeKey)?(int)GlobalVariableGet(modeKey):0);
      string modeText=(mode==POWERFULL_MODE_LOSS_RESCUE?"LOSS_RESCUE":(mode==POWERFULL_MODE_TREND_HOLD?"TREND_HOLD":"INITIALIZING"));
      FileWrite(h,(string)ticket,(string)pid,symbol,(side==POSITION_TYPE_BUY?"BUY":"SELL"),
         DoubleToString(PositionGetDouble(POSITION_VOLUME),2),DoubleToString(PositionGetDouble(POSITION_PRICE_OPEN),digits),
         DoubleToString(PositionGetDouble(POSITION_SL),digits),DoubleToString(PositionGetDouble(POSITION_PROFIT),2),
         DoubleToString(PositionGetDouble(POSITION_SWAP),2),DoubleToString(powerProjectedNet(ticket),2),
         DoubleToString(peakNet,2),DoubleToString(peakPrice,digits),modeText);
   }
   FileClose(h);
}
void powerSessionWriteSummary(string folder,datetime started,datetime ended,long sequence=0){
   if(!EnableEAReports||folder=="")return;
   int h=FileOpen(folder+"\\SESSION_SUMMARY.html",FILE_WRITE|FILE_TXT|FILE_ANSI);
   if(h==INVALID_HANDLE)return;
   string html="<!doctype html><html><head><meta charset='utf-8'><title>RAYYAN Session</title></head><body>"+
      "<h1>RAYYAN POWERFULL Test Session</h1><p>Session ID: "+powerSessionStamp(started)+"_"+(string)sequence+
      "</p><p>Start: "+TimeToString(started,TIME_DATE|TIME_SECONDS)+
      "</p><p>Algo Trading OFF: "+(ended>0?TimeToString(ended,TIME_DATE|TIME_SECONDS):"ACTIVE")+
      "</p><p>See LOSS_ANALYSIS.html, LOSS_RECORDER.csv, ENTRY_CANDLE_LOG.csv, TREND_CONTEXT_LOG.csv, OPEN_POSITIONS.csv and LOSS_RESCUE_MONITOR_V2.csv.</p>"+
      "<p>Late closing deals remain assigned to their original position session.</p></body></html>";
   FileWriteString(h,html); FileClose(h);
   int a=FileOpen(folder+"\\LOSS_ANALYSIS.html",FILE_WRITE|FILE_TXT|FILE_ANSI);
   if(a!=INVALID_HANDLE){FileWriteString(a,html);FileClose(a);}
}
void powerSessionStartNew(){
   powerSessionStart=TimeCurrent(); powerSessionEnd=0;
   powerSessionSequence=(GlobalVariableCheck("PW_SESSION_SEQUENCE")?(long)GlobalVariableGet("PW_SESSION_SEQUENCE")+1:1);
   GlobalVariableSet("PW_SESSION_SEQUENCE",(double)powerSessionSequence);
   GlobalVariableSet("PW_LAST_SESSION_START",(double)powerSessionStart);
   powerSessionId=powerSessionStamp(powerSessionStart)+"_"+(string)powerSessionSequence;
   powerSessionFolder=powerSessionFolderFromStart(powerSessionStart,powerSessionSequence);
   // Guard against a stale/reset terminal Global Variable sequence reusing an old folder.
   while(FileIsExist(powerSessionFolder+"\\RAYYAN_EXPERT_LIVE.txt") ||
         FileIsExist(powerSessionFolder+"\\SESSION_SUMMARY.html")){
      powerSessionSequence++;
      GlobalVariableSet("PW_SESSION_SEQUENCE",(double)powerSessionSequence);
      powerSessionId=powerSessionStamp(powerSessionStart)+"_"+(string)powerSessionSequence;
      powerSessionFolder=powerSessionFolderFromStart(powerSessionStart,powerSessionSequence);
   }
   powerLastSessionFolder=powerSessionFolder;
   if(EnableEAReports){
      FolderCreate(POWERFULL_REPORT_DIR); FolderCreate(powerSessionFolder);
      FolderCreate(powerSessionFolder+"\\SCREENSHOTS");
   }
   powerSessionActive=true; GlobalVariableSet("PW_ACTIVE_SESSION_START",(double)powerSessionStart);
   if(EnableEAReports){
      string livePath=powerSessionFolder+"\\RAYYAN_EXPERT_LIVE.txt";
      int live=FileOpen(livePath,FILE_WRITE|FILE_TXT|FILE_ANSI|FILE_SHARE_READ|FILE_SHARE_WRITE);
      if(live!=INVALID_HANDLE){
         FileWriteString(live,"RAYYAN EXPERT LIVE LOG | SESSION "+powerSessionId+" | Algo Trading ON | "+TimeToString(powerSessionStart,TIME_DATE|TIME_SECONDS)+"\r\n");
         FileWriteString(live,"Format: server_time | event | details\r\n");
         FileClose(live);
         powerExpertLogPath=livePath;
      }else Print("RAYYAN EXPERT LOG CREATE FAILED path=",livePath," error=",GetLastError());
   }
   powerExpertLog("SESSION_START","Algo Trading ON; new-session log created; old logs are not imported.");
   // Start a clean reporting window: attach positions already open at ALGO ON
   // to this session so only monitoring/closing activity from this session is reported.
   for(int p=PositionsTotal()-1;p>=0;p--){
      ulong ticket=PositionGetTicket(p);
      if(ticket==0||!PositionSelectByTicket(ticket)||
         (long)PositionGetInteger(POSITION_MAGIC)!=POWERFULL_MAGIC)continue;
      ulong positionId=(ulong)PositionGetInteger(POSITION_IDENTIFIER);
      GlobalVariableSet("PW_SID_"+(string)positionId,(double)powerSessionStart);
      GlobalVariableSet("PW_SID_SEQ_"+(string)positionId,(double)powerSessionSequence);
   }
   Print("RAYYAN SESSION START id=",powerSessionId," folder=",powerSessionFolder);
   powerSessionWriteOpenPositions(powerSessionFolder);
   powerSessionWriteSummary(powerSessionFolder,powerSessionStart,0,powerSessionSequence);
   powerRefreshAnalysisReports();
}
void powerSessionFinish(){
   if(!powerSessionActive)return;
   powerExpertLog("SESSION_END","Algo Trading OFF; session log closed.");
   powerSessionEnd=TimeCurrent(); powerSessionActive=false;
   GlobalVariableSet("PW_LAST_SESSION_START",(double)powerSessionStart);
   powerLastSessionFolder=powerSessionFolder;
   GlobalVariableDel("PW_ACTIVE_SESSION_START");
   powerSessionWriteOpenPositions(powerSessionFolder);
   powerSessionWriteSummary(powerSessionFolder,powerSessionStart,powerSessionEnd,powerSessionSequence);
   powerRefreshAnalysisReports();
   Print("RAYYAN SESSION END id=",powerSessionId," time=",TimeToString(powerSessionEnd,TIME_DATE|TIME_SECONDS),
         " open POWERFULL positions are retained in OPEN_POSITIONS.csv");
}
void powerSessionRefresh(){
   bool allowed=powerAlgoTradingEnabled();
   if(allowed&&!powerSessionActive)powerSessionStartNew();
   else if(!allowed&&powerSessionActive)powerSessionFinish();
   if(!allowed&&!powerSessionActive&&powerSessionStart==0&&GlobalVariableCheck("PW_LAST_SESSION_START"))
      powerSessionStart=(datetime)GlobalVariableGet("PW_LAST_SESSION_START");
}
string powerSessionLossPath(ulong positionId){return powerSessionPath(positionId,"LOSS_RECORDER.csv");}
string powerSessionCandlePath(ulong positionId){return powerSessionPath(positionId,"ENTRY_CANDLE_LOG.csv");}
void powerWriteLossRescueLog(ulong ticket,string symbol,bool isBuy,double net,double peakNet,
                             double peakPrice,double executable,double pullbackTicks,
                             int adverseTicks,string eventName){
   if(!EnableEAReports||ticket==0||!PositionSelectByTicket(ticket))return;
   ulong positionId=(ulong)PositionGetInteger(POSITION_IDENTIFIER);
   // Never mix an unassigned/pre-session position into the active session report.
   string folder=powerSessionFolderForPosition(positionId);
   if(folder=="")return;
   FolderCreate(folder);
   string filePath=folder+"\\LOSS_RESCUE_MONITOR_V2.csv";
   bool monitorFileExists=FileIsExist(filePath);
   int h=FileOpen(filePath,FILE_READ|FILE_WRITE|FILE_CSV|FILE_ANSI|FILE_SHARE_READ|FILE_SHARE_WRITE,';');
   // FILE_WRITE truncates an existing file. Use it only to create a new log;
   // never fall back to it when an existing monitor file cannot be opened.
   if(h==INVALID_HANDLE&&!monitorFileExists)
      h=FileOpen(filePath,FILE_WRITE|FILE_CSV|FILE_ANSI|FILE_SHARE_READ|FILE_SHARE_WRITE,';');
   if(h==INVALID_HANDLE){
      Print("POWERFULL LOSS_RESCUE LOG OPEN FAILED path=",filePath," err=",GetLastError());
      return;
   }
   if(FileSize(h)==0)
      FileWrite(h,"time","symbol","ticket","position_id","side","volume","entry_price",
         "market_price","projected_net","peak_net_tracked","giveback_from_peak",
         "peak_pullback_ticks","adverse_tick_count","mode","event");
   FileSeek(h,0,SEEK_END);
   int digits=(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS);
   double volume=PositionGetDouble(POSITION_VOLUME);
   double entry=PositionGetDouble(POSITION_PRICE_OPEN);
   int mode=(int)GlobalVariableGet("PW_HMODE_"+IntegerToString((long)ticket));
   FileWrite(h,TimeToString(TimeCurrent(),TIME_DATE|TIME_SECONDS),symbol,(string)ticket,(string)positionId,
      (isBuy?"BUY":"SELL"),DoubleToString(volume,2),DoubleToString(entry,digits),
      DoubleToString(executable,digits),DoubleToString(net,2),DoubleToString(peakNet,2),
      DoubleToString(peakNet-net,2),DoubleToString(pullbackTicks,1),(string)adverseTicks,
      (mode==POWERFULL_MODE_LOSS_RESCUE?"LOSS_RESCUE":"TREND_HOLD"),eventName);
   FileClose(h);
   powerExpertLog("LOSS_RESCUE_MONITOR","ticket="+(string)ticket+" symbol="+symbol+
      " side="+(isBuy?"BUY":"SELL")+" event="+eventName+
      " net="+DoubleToString(net,2)+" peak_net="+DoubleToString(peakNet,2)+
      " giveback="+DoubleToString(peakNet-net,2)+
      " price="+DoubleToString(executable,digits)+
      " pullback_ticks="+DoubleToString(pullbackTicks,1)+
      " adverse_ticks="+(string)adverseTicks);
}

string powerReportSide(ENUM_DEAL_TYPE type){
   if(type==DEAL_TYPE_BUY)return "BUY";
   if(type==DEAL_TYPE_SELL)return "SELL";
   return EnumToString(type);
}
void powerAppendDealRecord(ulong deal){
   if(deal==0||!HistoryDealSelect(deal))return;
   long dealMagic=(long)HistoryDealGetInteger(deal,DEAL_MAGIC);
   ulong positionId=(ulong)HistoryDealGetInteger(deal,DEAL_POSITION_ID);
   string dealSessionFolder=powerSessionFolderForPosition(positionId);
   // Entry must come from POWERFULL; after its position ID is linked to a
   // POWERFULL session, later manual exits are included regardless of deal magic.
   if(dealMagic!=POWERFULL_MAGIC&&dealSessionFolder=="")return;
   if(powerSessionDealSeen(deal))return;
   ENUM_DEAL_ENTRY dealEntry=(ENUM_DEAL_ENTRY)HistoryDealGetInteger(deal,DEAL_ENTRY);
   if(dealEntry==DEAL_ENTRY_IN||dealEntry==DEAL_ENTRY_INOUT){
      if(dealSessionFolder==""){
         if(dealMagic!=POWERFULL_MAGIC||!powerSessionActive)return;
         GlobalVariableSet("PW_SID_"+(string)positionId,(double)powerSessionStart);
      GlobalVariableSet("PW_SID_SEQ_"+(string)positionId,(double)powerSessionSequence);
         dealSessionFolder=powerSessionFolder;
      }
      // Preserve an existing position's original ON/OFF session mapping.
   }else if(dealSessionFolder=="")return;
   ENUM_DEAL_ENTRY entry=dealEntry;
   ENUM_DEAL_TYPE type=(ENUM_DEAL_TYPE)HistoryDealGetInteger(deal,DEAL_TYPE);
   datetime when=(datetime)HistoryDealGetInteger(deal,DEAL_TIME);
   string symbol=HistoryDealGetString(deal,DEAL_SYMBOL);
   int digits=(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS);
   double actualSL=0.0;
   string slState="NOT_AVAILABLE_AFTER_CLOSE";
   if(entry==DEAL_ENTRY_IN||entry==DEAL_ENTRY_INOUT){
      for(int p=PositionsTotal()-1;p>=0;p--){
         ulong ticket=PositionGetTicket(p);
         if(ticket==0||!PositionSelectByTicket(ticket))continue;
         if(PositionGetString(POSITION_SYMBOL)!=symbol||
            (long)PositionGetInteger(POSITION_MAGIC)!=POWERFULL_MAGIC)continue;
         if((ulong)PositionGetInteger(POSITION_IDENTIFIER)!=positionId)continue;
         actualSL=PositionGetDouble(POSITION_SL);
         slState=(actualSL>0.0?"SET":"MISSING");
         break;
      }
   }
   if(!EnableEAReports){
      powerSessionMarkDealSeen(deal);
      int statsSymbolIndex=-1;
      for(int si=0;si<ArraySize(powerSymbols);si++)if(powerSymbols[si]==symbol){statsSymbolIndex=si;break;}
      if(statsSymbolIndex>=0){powerDashboardStatsCalcMs[statsSymbolIndex]=0;powerStatsCalcMs[statsSymbolIndex]=0;}
      return;
   }
   int h=FileOpen(powerSessionLossPath(positionId),FILE_READ|FILE_WRITE|FILE_CSV|FILE_ANSI|FILE_SHARE_READ|FILE_SHARE_WRITE,';');
   if(h==INVALID_HANDLE){Print("POWERFULL REPORT CSV OPEN FAILED err=",GetLastError());return;}
   if(FileSize(h)==0)
      FileWrite(h,"time","deal_ticket","position_id","symbol","entry_type","side","volume","price",
                "sl_pips_setting","sl_price_distance","actual_sl_price","sl_state",
                "deal_profit","swap","commission","fee","net","reason","comment");
   FileSeek(h,0,SEEK_END);
   ulong rowStartSize=FileSize(h);
   double profit=HistoryDealGetDouble(deal,DEAL_PROFIT);
   double swap=HistoryDealGetDouble(deal,DEAL_SWAP);
   double commission=HistoryDealGetDouble(deal,DEAL_COMMISSION);
   double fee=HistoryDealGetDouble(deal,DEAL_FEE);
   uint rowWritten=FileWrite(h,TimeToString(when,TIME_DATE|TIME_SECONDS),(string)deal,(string)positionId,symbol,
      EnumToString(entry),powerReportSide(type),
      DoubleToString(HistoryDealGetDouble(deal,DEAL_VOLUME),8),
      DoubleToString(HistoryDealGetDouble(deal,DEAL_PRICE),digits),
      DoubleToString(PowerfullStopLossPips,2),
      (actualSL>0.0?DoubleToString(MathAbs(HistoryDealGetDouble(deal,DEAL_PRICE)-actualSL),digits):""),
      (actualSL>0.0?DoubleToString(actualSL,digits):""),
      slState,DoubleToString(profit,2),DoubleToString(swap,2),
      DoubleToString(commission,2),DoubleToString(fee,2),
      DoubleToString(profit+swap+commission+fee,2),
      EnumToString((ENUM_DEAL_REASON)HistoryDealGetInteger(deal,DEAL_REASON)),
      HistoryDealGetString(deal,DEAL_COMMENT));
   FileFlush(h);
   bool rowSaved=(rowWritten>0&&FileSize(h)>rowStartSize);
   FileClose(h);
   if(!rowSaved){
      Print("POWERFULL REPORT CSV WRITE FAILED deal=",deal," file=",powerSessionLossPath(positionId));
      return;
   }
   powerSessionMarkDealSeen(deal);
   int statsSymbolIndex=-1;
   for(int si=0;si<ArraySize(powerSymbols);si++)if(powerSymbols[si]==symbol){statsSymbolIndex=si;break;}
   if(statsSymbolIndex>=0){
      powerDashboardStatsCalcMs[statsSymbolIndex]=0;
      powerStatsCalcMs[statsSymbolIndex]=0;
   }
   powerRefreshAnalysisReports();
   if(entry==DEAL_ENTRY_OUT||entry==DEAL_ENTRY_OUT_BY||entry==DEAL_ENTRY_INOUT){
      if(dealSessionFolder!="")powerSessionWriteOpenPositions(dealSessionFolder);
   }
}
void powerWriteAnalysisReport(string targetPath,datetime sessionStart){
   if(!EnableEAReports||targetPath=="")return;
   datetime to=TimeCurrent(),from=to-90*86400;
   if(!HistorySelect(from,to))return;
   int h=FileOpen(targetPath,FILE_WRITE|FILE_TXT|FILE_ANSI);
   if(h==INVALID_HANDLE){Print("POWERFULL REPORT HTML OPEN FAILED path=",targetPath," err=",GetLastError());return;}
   int entries=0,closedPositions=0,wins=0,losses=0;
   double gross=0.0,net=0.0,totalSwap=0.0,totalCommission=0.0,totalFee=0.0;
   double bestTrade=0.0,worstTrade=0.0;bool haveClosed=false;
   ulong positionIds[];
   double positionGross[],positionSwap[],positionCommission[],positionFee[];
   bool positionHasExit[],positionStillOpen[];
   string rows="";
   for(int i=0;i<HistoryDealsTotal();i++){
      ulong deal=HistoryDealGetTicket(i);
      if(deal==0)continue;
      ulong positionId=(ulong)HistoryDealGetInteger(deal,DEAL_POSITION_ID);
      string sessionKey="PW_SID_"+(string)positionId;
      bool trackedPosition=GlobalVariableCheck(sessionKey);
      long dealMagic=(long)HistoryDealGetInteger(deal,DEAL_MAGIC);
      if(dealMagic!=POWERFULL_MAGIC&&!trackedPosition)continue;
      if(sessionStart>0&&(!trackedPosition||(datetime)GlobalVariableGet(sessionKey)!=sessionStart))continue;
      datetime dealTime=(datetime)HistoryDealGetInteger(deal,DEAL_TIME);
      if(sessionStart>0&&dealTime<sessionStart)continue; // Exclude transactions from before this ALGO ON session.
      string symbol=HistoryDealGetString(deal,DEAL_SYMBOL);
      ENUM_DEAL_ENTRY en=(ENUM_DEAL_ENTRY)HistoryDealGetInteger(deal,DEAL_ENTRY);
      ENUM_DEAL_TYPE side=(ENUM_DEAL_TYPE)HistoryDealGetInteger(deal,DEAL_TYPE);
      double profit=HistoryDealGetDouble(deal,DEAL_PROFIT),swap=HistoryDealGetDouble(deal,DEAL_SWAP);
      double commission=HistoryDealGetDouble(deal,DEAL_COMMISSION),fee=HistoryDealGetDouble(deal,DEAL_FEE);
      double dealNet=profit+swap+commission+fee;
      int idx=-1;for(int p=0;p<ArraySize(positionIds);p++)if(positionIds[p]==positionId){idx=p;break;}
      if(idx<0){idx=ArraySize(positionIds);ArrayResize(positionIds,idx+1);ArrayResize(positionGross,idx+1);
         ArrayResize(positionSwap,idx+1);ArrayResize(positionCommission,idx+1);ArrayResize(positionFee,idx+1);
         ArrayResize(positionHasExit,idx+1);ArrayResize(positionStillOpen,idx+1);
         positionIds[idx]=positionId;positionGross[idx]=0.0;positionSwap[idx]=0.0;
         positionCommission[idx]=0.0;positionFee[idx]=0.0;positionHasExit[idx]=false;positionStillOpen[idx]=false;}
      positionGross[idx]+=profit;positionSwap[idx]+=swap;positionCommission[idx]+=commission;positionFee[idx]+=fee;
      if(en==DEAL_ENTRY_IN||en==DEAL_ENTRY_INOUT)entries++;
      if(en==DEAL_ENTRY_OUT||en==DEAL_ENTRY_OUT_BY||en==DEAL_ENTRY_INOUT)positionHasExit[idx]=true;
      rows+="<tr><td>"+TimeToString((datetime)HistoryDealGetInteger(deal,DEAL_TIME),TIME_DATE|TIME_MINUTES)+
         "</td><td>"+(string)positionId+"</td><td>"+symbol+"</td><td>"+EnumToString(en)+
         "</td><td>"+powerReportSide(side)+"</td><td>"+DoubleToString(HistoryDealGetDouble(deal,DEAL_VOLUME),2)+
         "</td><td>"+DoubleToString(HistoryDealGetDouble(deal,DEAL_PRICE),(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS))+
         "</td><td>"+DoubleToString(profit,2)+"</td><td>"+DoubleToString(swap,2)+
         "</td><td>"+DoubleToString(commission,2)+"</td><td>"+DoubleToString(fee,2)+
         "</td><td>"+DoubleToString(dealNet,2)+"</td><td>"+EnumToString((ENUM_DEAL_REASON)HistoryDealGetInteger(deal,DEAL_REASON))+"</td></tr>";
   }
   for(int p=PositionsTotal()-1;p>=0;p--){ulong ticket=PositionGetTicket(p);
      if(ticket==0||!PositionSelectByTicket(ticket)||(long)PositionGetInteger(POSITION_MAGIC)!=POWERFULL_MAGIC)continue;
      ulong pid=(ulong)PositionGetInteger(POSITION_IDENTIFIER);
      for(int q=0;q<ArraySize(positionIds);q++)if(positionIds[q]==pid){positionStillOpen[q]=true;break;}}
   for(int q=0;q<ArraySize(positionIds);q++){if(!positionHasExit[q]||positionStillOpen[q])continue;
      double tradeNet=positionGross[q]+positionSwap[q]+positionCommission[q]+positionFee[q];
      closedPositions++;gross+=positionGross[q];totalSwap+=positionSwap[q];totalCommission+=positionCommission[q];totalFee+=positionFee[q];net+=tradeNet;
      if(tradeNet>0.0)wins++;else if(tradeNet<0.0)losses++;
      if(!haveClosed){bestTrade=tradeNet;worstTrade=tradeNet;haveClosed=true;}
      else{bestTrade=MathMax(bestTrade,tradeNet);worstTrade=MathMin(worstTrade,tradeNet);}}
   double winRate=(closedPositions>0?100.0*(double)wins/(double)closedPositions:0.0);
   string html="<!doctype html><html><head><meta charset='utf-8'><meta name='viewport' content='width=device-width,initial-scale=1'>"+
      "<title>Rayyan POWERFULL Analysis</title><style>body{font-family:Arial,sans-serif;margin:18px;color:#202124;background:#f7f8fa}"+
      ".cards{display:grid;grid-template-columns:repeat(auto-fit,minmax(135px,1fr));gap:10px}.card{background:#fff;border:1px solid #ddd;border-radius:8px;padding:12px}"+
      ".value{font-size:21px;font-weight:bold;margin-top:5px}table{border-collapse:collapse;width:100%;background:#fff;margin-top:12px}"+
      "th,td{border:1px solid #ddd;padding:8px;text-align:left;font-size:13px;white-space:nowrap}th{background:#eef1f5}.tablewrap{overflow-x:auto}</style></head><body>"+
      "<h1>Rayyan POWERFULL — Loss Analysis</h1><p>Period: "+(sessionStart>0?"ON/OFF session "+powerSessionStamp(sessionStart):"Last 90 days")+
      " | Generated: "+TimeToString(to,TIME_DATE|TIME_SECONDS)+"</p><div class='cards'>"+
      "<div class='card'>Entry Deals<div class='value'>"+IntegerToString(entries)+"</div></div>"+
      "<div class='card'>Closed Positions<div class='value'>"+IntegerToString(closedPositions)+"</div></div>"+
      "<div class='card'>Winrate by Position<div class='value'>"+DoubleToString(winRate,2)+"%</div></div>"+
      "<div class='card'>Win / Loss<div class='value'>"+IntegerToString(wins)+" / "+IntegerToString(losses)+"</div></div>"+
      "<div class='card'>Gross Profit<div class='value'>"+DoubleToString(gross,2)+"</div></div>"+
      "<div class='card'>Swap<div class='value'>"+DoubleToString(totalSwap,2)+"</div></div>"+
      "<div class='card'>Commission<div class='value'>"+DoubleToString(totalCommission,2)+"</div></div>"+
      "<div class='card'>Fee<div class='value'>"+DoubleToString(totalFee,2)+"</div></div>"+
      "<div class='card'>Net Realized<div class='value'>"+DoubleToString(net,2)+"</div></div>"+
      "<div class='card'>Best Position Net<div class='value'>"+(haveClosed?DoubleToString(bestTrade,2):"0.00")+"</div></div>"+
      "<div class='card'>Worst Position Net<div class='value'>"+(haveClosed?DoubleToString(worstTrade,2):"0.00")+"</div></div></div>"+
      "<p>Trend structure at entry and final position outcome: TREND_CONTEXT_LOG.csv (observation only)</p>"+
      "<p>Per-ticket projected net, peak net and live rescue decision: LOSS_RESCUE_MONITOR_V2.csv</p>"+
      "<div class='tablewrap'><table><thead><tr><th>Time</th><th>Position ID</th><th>Symbol</th><th>Deal</th><th>Side</th>"+
      "<th>Volume</th><th>Price</th><th>Gross</th><th>Swap</th><th>Commission</th><th>Fee</th><th>Net/Deal</th><th>Reason</th></tr></thead><tbody>"+
      rows+"</tbody></table></div></body></html>";
   FileWriteString(h,html);FileFlush(h);FileClose(h);
}

void powerRefreshAnalysisReports(){
   if(!EnableEAReports)return;
   FolderCreate(POWERFULL_REPORT_DIR);
   string sessionFolder=(powerSessionActive?powerSessionFolder:powerLastSessionFolder);
   datetime sessionStart=(powerSessionActive?powerSessionStart:0);
   // The root shortcut report mirrors the latest ALGO ON session, never a 90-day history dump.
   if(!powerSessionActive&&sessionFolder!=""){
      int rootCut=StringFind(sessionFolder,"SESSION_");
      if(rootCut>=0){
         string rootStamp=StringSubstr(sessionFolder,rootCut+8);
         if(StringLen(rootStamp)>=15){
            string rootDate=StringSubstr(rootStamp,0,4)+"."+StringSubstr(rootStamp,4,2)+"."+StringSubstr(rootStamp,6,2);
            string rootTime=StringSubstr(rootStamp,9,2)+":"+StringSubstr(rootStamp,11,2)+":"+StringSubstr(rootStamp,13,2);
            sessionStart=StringToTime(rootDate+" "+rootTime);
         }
      }
   }
   if(sessionFolder!="")powerWriteAnalysisReport(POWERFULL_ANALYSIS_FILE,sessionStart);
   if(!powerSessionActive&&sessionFolder!=""){
      int cut=StringFind(sessionFolder,"SESSION_");
      if(cut>=0){
         string stamp=StringSubstr(sessionFolder,cut+8);
         if(StringLen(stamp)>=15){
            string d=StringSubstr(stamp,0,4)+"."+StringSubstr(stamp,4,2)+"."+StringSubstr(stamp,6,2);
            string t=StringSubstr(stamp,9,2)+":"+StringSubstr(stamp,11,2)+":"+StringSubstr(stamp,13,2);
            sessionStart=StringToTime(d+" "+t);
         }
      }
   }
   if(sessionFolder!=""){
      FolderCreate(sessionFolder);
      powerWriteAnalysisReport(sessionFolder+"\\LOSS_ANALYSIS.html",sessionStart);
      powerSessionWriteOpenPositions(sessionFolder);
   }
}

void powerCaptureEntryCandle(ulong deal){
   if(!EnableEAReports)return;
   // Observational recorder only: this function runs after MT5 confirms an entry deal.
   if(deal==0||!HistoryDealSelect(deal))return;
   if((long)HistoryDealGetInteger(deal,DEAL_MAGIC)!=POWERFULL_MAGIC)return;
   if(GlobalVariableCheck("PW_CANDLE_"+(string)deal))return;
   GlobalVariableSet("PW_CANDLE_"+(string)deal,(double)TimeCurrent());
   ENUM_DEAL_ENTRY entry=(ENUM_DEAL_ENTRY)HistoryDealGetInteger(deal,DEAL_ENTRY);
   if(entry!=DEAL_ENTRY_IN&&entry!=DEAL_ENTRY_INOUT)return;

   string symbol=HistoryDealGetString(deal,DEAL_SYMBOL);
   ENUM_DEAL_TYPE dealType=(ENUM_DEAL_TYPE)HistoryDealGetInteger(deal,DEAL_TYPE);
   if(dealType!=DEAL_TYPE_BUY&&dealType!=DEAL_TYPE_SELL)return;
   string side=(dealType==DEAL_TYPE_BUY?"BUY":"SELL");
   datetime when=(datetime)HistoryDealGetInteger(deal,DEAL_TIME);
   ulong positionId=(ulong)HistoryDealGetInteger(deal,DEAL_POSITION_ID);
   double entryPrice=HistoryDealGetDouble(deal,DEAL_PRICE);
   double volume=HistoryDealGetDouble(deal,DEAL_VOLUME);
   int digits=(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS);
   double point=SymbolInfoDouble(symbol,SYMBOL_POINT);
   MqlTick tick; ZeroMemory(tick);
   bool hasTick=SymbolInfoTick(symbol,tick);
   double candleOpen=iOpen(symbol,PERIOD_M5,0);
   double candleHigh=iHigh(symbol,PERIOD_M5,0);
   double candleLow=iLow(symbol,PERIOD_M5,0);
   double candleClose=iClose(symbol,PERIOD_M5,0);
   // Use the EA's live-tick fallback only when the broker's current M5 OHLC is unavailable.
   for(int k=0;k<ArraySize(powerSymbols);k++){
      if(powerSymbols[k]==symbol&&powerD1FallbackBar[k]>0){
         if(candleOpen<=0.0)candleOpen=powerD1FallbackOpen[k];
         if(candleHigh<=0.0)candleHigh=powerD1FallbackHigh[k];
         if(candleLow<=0.0)candleLow=powerD1FallbackLow[k];
         break;
      }
   }
   string candleColor=(candleOpen>0.0&&candleClose>0.0?
      (candleClose>candleOpen?"BULL":(candleClose<candleOpen?"BEAR":"DOJI")):"OHLC_UNAVAILABLE");
   double extremeDistance=(side=="BUY"&&candleLow>0.0?entryPrice-candleLow:
      (side=="SELL"&&candleHigh>0.0?candleHigh-entryPrice:0.0));
   double sl=0.0;
   for(int p=PositionsTotal()-1;p>=0;p--){
      ulong ticket=PositionGetTicket(p);
      if(ticket==0||!PositionSelectByTicket(ticket))continue;
      if(PositionGetString(POSITION_SYMBOL)!=symbol||
         (long)PositionGetInteger(POSITION_MAGIC)!=POWERFULL_MAGIC)continue;
      if((ulong)PositionGetInteger(POSITION_IDENTIFIER)==positionId){
         sl=PositionGetDouble(POSITION_SL); break;
      }
   }

   FolderCreate(POWERFULL_REPORT_DIR);
   string stamp=TimeToString(when,TIME_DATE|TIME_MINUTES|TIME_SECONDS);
   StringReplace(stamp,".",""); StringReplace(stamp,":",""); StringReplace(stamp," ","_");
   string safeSymbol=symbol; StringReplace(safeSymbol,".","_");
   string imagePath=POWERFULL_REPORT_DIR+"\\ENTRY_"+safeSymbol+"_"+stamp+"_"+(string)deal+".png";
   long chart=0;
   // Capture only a chart that actually displays this traded symbol on M5.
   for(long candidate=ChartFirst();candidate>=0;candidate=ChartNext(candidate)){
      if(ChartSymbol(candidate)==symbol&&ChartPeriod(candidate)==PERIOD_M5){chart=candidate;break;}
   }
   bool shot=false;
   string shotState="NO_MATCHING_M5_CHART";
   if(chart>0){
      ResetLastError();
      string sessionImage=powerSessionPath(positionId,"SCREENSHOTS\\ENTRY_"+safeSymbol+"_"+stamp+"_"+(string)deal+".png");
      shot=ChartScreenShot(chart,sessionImage,1280,720,ALIGN_RIGHT);
      imagePath=sessionImage;
      shotState=(shot?"SAVED":"FAILED_"+IntegerToString(GetLastError()));
   }

   int h=FileOpen(powerSessionCandlePath(positionId),
      FILE_READ|FILE_WRITE|FILE_CSV|FILE_ANSI|FILE_SHARE_READ|FILE_SHARE_WRITE,';');
   if(h==INVALID_HANDLE){
      Print("RAYYAN ENTRY CANDLE CSV OPEN FAILED deal=",deal," err=",GetLastError(),
            " screenshot=",shotState," path=",imagePath);
      return;
   }
   if(FileSize(h)==0)
      FileWrite(h,"time","deal_ticket","position_id","symbol","side","volume","entry_price",
         "bid_at_record","ask_at_record","m5_open","m5_high","m5_low","m5_close",
         "candle_color","distance_from_extreme","distance_points","sl_price",
         "screenshot_status","screenshot_file");
   FileSeek(h,0,SEEK_END);
   double bid=(hasTick?tick.bid:0.0), ask=(hasTick?tick.ask:0.0);
   FileWrite(h,TimeToString(when,TIME_DATE|TIME_SECONDS),(string)deal,(string)positionId,
      symbol,side,DoubleToString(volume,8),DoubleToString(entryPrice,digits),
      (bid>0.0?DoubleToString(bid,digits):""),(ask>0.0?DoubleToString(ask,digits):""),
      (candleOpen>0.0?DoubleToString(candleOpen,digits):""),
      (candleHigh>0.0?DoubleToString(candleHigh,digits):""),
      (candleLow>0.0?DoubleToString(candleLow,digits):""),
      (candleClose>0.0?DoubleToString(candleClose,digits):""),candleColor,
      DoubleToString(extremeDistance,digits),
      (point>0.0?DoubleToString(extremeDistance/point,1):""),
      (sl>0.0?DoubleToString(sl,digits):""),shotState,(shot?imagePath:""));
   FileClose(h);
   Print("RAYYAN ENTRY CANDLE RECORDED deal=",deal," side=",side,
      " symbol=",symbol," screenshot=",shotState," csv=",powerSessionCandlePath(positionId));
}


string powerTrendStructureName(int direction){
   if(direction>0)return "BULLISH_HH_HL";
   if(direction<0)return "BEARISH_LH_LL";
   return "UNCONFIRMED_MIXED";
}
string powerTrendCandleName(int direction){
   if(direction>0)return "BULLISH_CANDLE";
   if(direction<0)return "BEARISH_CANDLE";
   return "DOJI_OR_UNAVAILABLE";
}
string powerTrendContextName(int contextCode){
   if(contextCode==1)return "WITH_TREND";
   if(contextCode==-1)return "COUNTER_TREND";
   if(contextCode==2)return "TREND_CONFLICT";
   return "UNCONFIRMED";
}
void powerRecordTrendContext(ulong deal){
   // OBSERVATION ONLY: called after a broker-confirmed deal; never controls trading.
   if(!EnableEAReports||deal==0||!HistoryDealSelect(deal))return;
   ulong positionId=(ulong)HistoryDealGetInteger(deal,DEAL_POSITION_ID);
   if(positionId==0)return;
   ENUM_DEAL_ENTRY entry=(ENUM_DEAL_ENTRY)HistoryDealGetInteger(deal,DEAL_ENTRY);
   string sideKey="PW_TCTX_SIDE_"+(string)positionId;
   string doneKey="PW_TCTX_DONE_"+(string)positionId;
   if(entry==DEAL_ENTRY_IN||entry==DEAL_ENTRY_INOUT){
      if((long)HistoryDealGetInteger(deal,DEAL_MAGIC)!=POWERFULL_MAGIC||GlobalVariableCheck("PW_TCTX_LOGGED_"+(string)positionId))return;
      string symbol=HistoryDealGetString(deal,DEAL_SYMBOL);
      ENUM_DEAL_TYPE dealType=(ENUM_DEAL_TYPE)HistoryDealGetInteger(deal,DEAL_TYPE);
      if(dealType!=DEAL_TYPE_BUY&&dealType!=DEAL_TYPE_SELL)return;
      int side=(GlobalVariableCheck(sideKey)?(int)GlobalVariableGet(sideKey):(dealType==DEAL_TYPE_BUY?1:-1));
      int h4=0,h1=0,m15=0,m5=0,h4Live=0,h1Live=0,m15Live=0,m5Live=0,contextCode=0;
      if(GlobalVariableCheck(sideKey)){
         h4=(GlobalVariableCheck("PW_TCTX_H4_"+(string)positionId)?(int)GlobalVariableGet("PW_TCTX_H4_"+(string)positionId):0);
         h1=(GlobalVariableCheck("PW_TCTX_H1_"+(string)positionId)?(int)GlobalVariableGet("PW_TCTX_H1_"+(string)positionId):0);
         m15=(GlobalVariableCheck("PW_TCTX_M15_"+(string)positionId)?(int)GlobalVariableGet("PW_TCTX_M15_"+(string)positionId):0);
         m5=(GlobalVariableCheck("PW_TCTX_M5_"+(string)positionId)?(int)GlobalVariableGet("PW_TCTX_M5_"+(string)positionId):0);
         h4Live=(GlobalVariableCheck("PW_TCTX_H4LIVE_"+(string)positionId)?(int)GlobalVariableGet("PW_TCTX_H4LIVE_"+(string)positionId):0);
         h1Live=(GlobalVariableCheck("PW_TCTX_H1LIVE_"+(string)positionId)?(int)GlobalVariableGet("PW_TCTX_H1LIVE_"+(string)positionId):0);
         m15Live=(GlobalVariableCheck("PW_TCTX_M15LIVE_"+(string)positionId)?(int)GlobalVariableGet("PW_TCTX_M15LIVE_"+(string)positionId):0);
         m5Live=(GlobalVariableCheck("PW_TCTX_M5LIVE_"+(string)positionId)?(int)GlobalVariableGet("PW_TCTX_M5LIVE_"+(string)positionId):0);
         contextCode=(GlobalVariableCheck("PW_TCTX_CODE_"+(string)positionId)?(int)GlobalVariableGet("PW_TCTX_CODE_"+(string)positionId):0);
      }else{
         h4=powerConfirmedSwingStructure(symbol,PERIOD_H4);
         h1=powerConfirmedSwingStructure(symbol,PERIOD_H1);
         m15=powerConfirmedSwingStructure(symbol,PERIOD_M15);
         m5=powerConfirmedSwingStructure(symbol,PERIOD_M5);
         if(h4!=0&&h1!=0){
            if(h4!=h1)contextCode=2;
            else if(h4==side)contextCode=1;
            else contextCode=-1;
         }
         h4Live=powerLiveCandleDirection(symbol,PERIOD_H4);
         h1Live=powerLiveCandleDirection(symbol,PERIOD_H1);
         m15Live=powerLiveCandleDirection(symbol,PERIOD_M15);
         m5Live=powerLiveCandleDirection(symbol,PERIOD_M5);
         GlobalVariableSet(sideKey,(double)side);
         GlobalVariableSet("PW_TCTX_H4_"+(string)positionId,(double)h4);
         GlobalVariableSet("PW_TCTX_H1_"+(string)positionId,(double)h1);
         GlobalVariableSet("PW_TCTX_M15_"+(string)positionId,(double)m15);
         GlobalVariableSet("PW_TCTX_M5_"+(string)positionId,(double)m5);
         GlobalVariableSet("PW_TCTX_H4LIVE_"+(string)positionId,(double)h4Live);
         GlobalVariableSet("PW_TCTX_H1LIVE_"+(string)positionId,(double)h1Live);
         GlobalVariableSet("PW_TCTX_M15LIVE_"+(string)positionId,(double)m15Live);
         GlobalVariableSet("PW_TCTX_M5LIVE_"+(string)positionId,(double)m5Live);
         GlobalVariableSet("PW_TCTX_CODE_"+(string)positionId,(double)contextCode);
      }
      string filePath=powerSessionPath(positionId,"TREND_CONTEXT_LOG.csv");
      if(filePath=="")return;
      int h=FileOpen(filePath,FILE_READ|FILE_WRITE|FILE_CSV|FILE_ANSI|FILE_SHARE_READ|FILE_SHARE_WRITE,';');
      if(h==INVALID_HANDLE){Print("RAYYAN TREND CONTEXT CSV OPEN FAILED position_id=",positionId," err=",GetLastError());return;}
      if(FileSize(h)==0)FileWrite(h,"event","time","deal_ticket","position_id","symbol","side","entry_price","volume",
         "h4_structure","h1_structure","m15_structure","m5_structure","h4_live_candle","h1_live_candle",
         "m15_live_candle","m5_live_candle","entry_context","outcome","realized_net","close_reason");
      FileSeek(h,0,SEEK_END);
      ulong entryRowStartSize=FileSize(h);
      int digits=(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS);
      FileWrite(h,"ENTRY",TimeToString((datetime)HistoryDealGetInteger(deal,DEAL_TIME),TIME_DATE|TIME_SECONDS),
         (string)deal,(string)positionId,symbol,(side>0?"BUY":"SELL"),
         DoubleToString(HistoryDealGetDouble(deal,DEAL_PRICE),digits),
         DoubleToString(HistoryDealGetDouble(deal,DEAL_VOLUME),8),
         powerTrendStructureName(h4),powerTrendStructureName(h1),powerTrendStructureName(m15),powerTrendStructureName(m5),
         powerTrendCandleName(h4Live),powerTrendCandleName(h1Live),
         powerTrendCandleName(m15Live),powerTrendCandleName(m5Live),
         powerTrendContextName(contextCode),"","","");
      FileFlush(h);
      bool entryRowSaved=(FileSize(h)>entryRowStartSize);
      FileClose(h);
      if(entryRowSaved)GlobalVariableSet("PW_TCTX_LOGGED_"+(string)positionId,(double)TimeCurrent());
      else Print("RAYYAN TREND CONTEXT ENTRY WRITE FAILED position_id=",positionId);
      Print("RAYYAN TREND CONTEXT ENTRY RECORDED position_id=",positionId," side=",(side>0?"BUY":"SELL"),
         " H4=",powerTrendStructureName(h4)," H1=",powerTrendStructureName(h1),
         " M15=",powerTrendStructureName(m15)," M5=",powerTrendStructureName(m5),
         " context=",powerTrendContextName(contextCode));
      return;
   }
   if(entry!=DEAL_ENTRY_OUT&&entry!=DEAL_ENTRY_OUT_BY&&entry!=DEAL_ENTRY_INOUT)return;
   if(GlobalVariableCheck(doneKey))return;
   // Do not label partial closes as final outcomes.
   for(int p=PositionsTotal()-1;p>=0;p--){
      ulong ticket=PositionGetTicket(p);
      if(ticket==0||!PositionSelectByTicket(ticket))continue;
      if((ulong)PositionGetInteger(POSITION_IDENTIFIER)==positionId)return;
   }
   if(!HistorySelectByPosition(positionId)){
      Print("RAYYAN TREND CONTEXT HISTORY WAIT position_id=",positionId," err=",GetLastError());return;
   }
   double realizedNet=0.0;bool hasStopLoss=false,hasStopOut=false;
   datetime exitTime=0;string closeReason="UNKNOWN";
   string symbol=HistoryDealGetString(deal,DEAL_SYMBOL);
   for(int i=0;i<HistoryDealsTotal();i++){
      ulong historyDeal=HistoryDealGetTicket(i);if(historyDeal==0)continue;
      realizedNet+=HistoryDealGetDouble(historyDeal,DEAL_PROFIT)+HistoryDealGetDouble(historyDeal,DEAL_SWAP)+
         HistoryDealGetDouble(historyDeal,DEAL_COMMISSION)+HistoryDealGetDouble(historyDeal,DEAL_FEE);
      ENUM_DEAL_ENTRY historyEntry=(ENUM_DEAL_ENTRY)HistoryDealGetInteger(historyDeal,DEAL_ENTRY);
      if(historyEntry==DEAL_ENTRY_OUT||historyEntry==DEAL_ENTRY_OUT_BY||historyEntry==DEAL_ENTRY_INOUT){
         ENUM_DEAL_REASON reason=(ENUM_DEAL_REASON)HistoryDealGetInteger(historyDeal,DEAL_REASON);
         if(reason==DEAL_REASON_SL)hasStopLoss=true;
         if(reason==DEAL_REASON_SO)hasStopOut=true;
         datetime candidateTime=(datetime)HistoryDealGetInteger(historyDeal,DEAL_TIME);
         if(candidateTime>=exitTime){exitTime=candidateTime;closeReason=EnumToString(reason);}
      }
   }
   string outcome=(hasStopLoss?"STOP_LOSS":(hasStopOut?"STOP_OUT":
      (realizedNet>0.0?"PROFIT":(realizedNet<0.0?"LOSS":"BREAKEVEN"))));
   if(hasStopLoss)closeReason="DEAL_REASON_SL";else if(hasStopOut)closeReason="DEAL_REASON_SO";
   string filePath=powerSessionPath(positionId,"TREND_CONTEXT_LOG.csv");
   if(filePath=="")return;
   int h=FileOpen(filePath,FILE_READ|FILE_WRITE|FILE_CSV|FILE_ANSI|FILE_SHARE_READ|FILE_SHARE_WRITE,';');
   if(h==INVALID_HANDLE){Print("RAYYAN TREND CONTEXT CLOSE CSV OPEN FAILED position_id=",positionId," err=",GetLastError());return;}
   if(FileSize(h)==0)FileWrite(h,"event","time","deal_ticket","position_id","symbol","side","entry_price","volume",
      "h4_structure","h1_structure","m15_structure","m5_structure","h4_live_candle","h1_live_candle",
      "m15_live_candle","m5_live_candle","entry_context","outcome","realized_net","close_reason");
   FileSeek(h,0,SEEK_END);
   ulong closeRowStartSize=FileSize(h);
   int side=(GlobalVariableCheck(sideKey)?(int)GlobalVariableGet(sideKey):0);
   int h4=(GlobalVariableCheck("PW_TCTX_H4_"+(string)positionId)?(int)GlobalVariableGet("PW_TCTX_H4_"+(string)positionId):0);
   int h1=(GlobalVariableCheck("PW_TCTX_H1_"+(string)positionId)?(int)GlobalVariableGet("PW_TCTX_H1_"+(string)positionId):0);
   int m15=(GlobalVariableCheck("PW_TCTX_M15_"+(string)positionId)?(int)GlobalVariableGet("PW_TCTX_M15_"+(string)positionId):0);
   int m5=(GlobalVariableCheck("PW_TCTX_M5_"+(string)positionId)?(int)GlobalVariableGet("PW_TCTX_M5_"+(string)positionId):0);
   int h4Live=(GlobalVariableCheck("PW_TCTX_H4LIVE_"+(string)positionId)?(int)GlobalVariableGet("PW_TCTX_H4LIVE_"+(string)positionId):0);
   int h1Live=(GlobalVariableCheck("PW_TCTX_H1LIVE_"+(string)positionId)?(int)GlobalVariableGet("PW_TCTX_H1LIVE_"+(string)positionId):0);
   int m15Live=(GlobalVariableCheck("PW_TCTX_M15LIVE_"+(string)positionId)?(int)GlobalVariableGet("PW_TCTX_M15LIVE_"+(string)positionId):0);
   int m5Live=(GlobalVariableCheck("PW_TCTX_M5LIVE_"+(string)positionId)?(int)GlobalVariableGet("PW_TCTX_M5LIVE_"+(string)positionId):0);
   int contextCode=(GlobalVariableCheck("PW_TCTX_CODE_"+(string)positionId)?(int)GlobalVariableGet("PW_TCTX_CODE_"+(string)positionId):0);
   FileWrite(h,"CLOSED",TimeToString(exitTime,TIME_DATE|TIME_SECONDS),(string)deal,(string)positionId,
      symbol,(side>0?"BUY":(side<0?"SELL":"UNKNOWN")),"","",
      powerTrendStructureName(h4),powerTrendStructureName(h1),powerTrendStructureName(m15),powerTrendStructureName(m5),
      powerTrendCandleName(h4Live),powerTrendCandleName(h1Live),
      powerTrendCandleName(m15Live),powerTrendCandleName(m5Live),
      powerTrendContextName(contextCode),outcome,DoubleToString(realizedNet,2),closeReason);
   FileFlush(h);
   bool closeRowSaved=(FileSize(h)>closeRowStartSize);
   FileClose(h);
   if(closeRowSaved)GlobalVariableSet(doneKey,(double)TimeCurrent());
   else Print("RAYYAN TREND CONTEXT CLOSE WRITE FAILED position_id=",positionId);
   Print("RAYYAN TREND CONTEXT CLOSED position_id=",positionId," outcome=",outcome,
      " net=",DoubleToString(realizedNet,2)," entry_context=",powerTrendContextName(contextCode)," reason=",closeReason);
}

void OnTradeTransaction(const MqlTradeTransaction &trans,const MqlTradeRequest &request,const MqlTradeResult &result){
   if(trans.type!=TRADE_TRANSACTION_DEAL_ADD||trans.deal==0)return;
   if(!HistoryDealSelect(trans.deal))return;
   long dealMagic=(long)HistoryDealGetInteger(trans.deal,DEAL_MAGIC);
   ulong positionId=(ulong)HistoryDealGetInteger(trans.deal,DEAL_POSITION_ID);
   bool trackedPowerfullPosition=GlobalVariableCheck("PW_SID_"+(string)positionId);
   // Accept a non-EA deal magic only for a position previously linked to
   // POWERFULL. This captures manual exits without admitting unrelated trades.
   if(dealMagic!=POWERFULL_MAGIC&&!trackedPowerfullPosition)return;
   // A broker-confirmed POWERFULL deal invalidates dashboard statistics.
   // The timer performs the actual redraw outside the trade-transaction callback.
   powerDashboardNeedsRefresh=true;
   for(int dashboardIndex=0;dashboardIndex<ArraySize(powerSymbols);dashboardIndex++)
      if(powerSymbols[dashboardIndex]==trans.symbol)powerDashboardStatsCalcMs[dashboardIndex]=0;
   powerSessionRefresh();
   long dealEntry=(long)HistoryDealGetInteger(trans.deal,DEAL_ENTRY);
   long dealType=(long)HistoryDealGetInteger(trans.deal,DEAL_TYPE);
   powerExpertLog("TRADE_DEAL","deal="+(string)trans.deal+" position_id="+(string)positionId+
      " symbol="+trans.symbol+" entry_type="+EnumToString((ENUM_DEAL_ENTRY)dealEntry)+
      " deal_type="+EnumToString((ENUM_DEAL_TYPE)dealType)+
      " price="+DoubleToString(HistoryDealGetDouble(trans.deal,DEAL_PRICE),(int)SymbolInfoInteger(trans.symbol,SYMBOL_DIGITS))+
      " volume="+DoubleToString(HistoryDealGetDouble(trans.deal,DEAL_VOLUME),2)+
      " profit="+DoubleToString(HistoryDealGetDouble(trans.deal,DEAL_PROFIT),2)+
      " reason="+EnumToString((ENUM_DEAL_REASON)HistoryDealGetInteger(trans.deal,DEAL_REASON))+
      " comment="+HistoryDealGetString(trans.deal,DEAL_COMMENT));
   powerAppendDealRecord(trans.deal);
   if(dealMagic==POWERFULL_MAGIC)
      powerCaptureEntryCandle(trans.deal); // Entry diagnostics only; never gates or delays an order.
   powerRecordTrendContext(trans.deal); // Trend observation only; never gates or delays trading.
}


#define RAYYAN_DASH_PREFIX "RAYYAN_DASH_"
uint powerDashboardLastMs=0;
bool powerDashboardNeedsRefresh=true;
datetime powerDashboardStructureBar[3][4];
int powerDashboardStructureValue[3][4];
uint powerLastSessionRefreshMs=0;
uint powerLastHarmonicRefreshMs=0;
uint powerLastFiboRefreshMs=0;

void powerDashboardLabel(string name,string value,int x,int y,color clr,int size=9){
   if(ObjectFind(0,name)<0)ObjectCreate(0,name,OBJ_LABEL,0,0,0);
   ObjectSetInteger(0,name,OBJPROP_CORNER,CORNER_LEFT_UPPER);
   ObjectSetInteger(0,name,OBJPROP_XDISTANCE,x);
   ObjectSetInteger(0,name,OBJPROP_YDISTANCE,y);
   ObjectSetInteger(0,name,OBJPROP_COLOR,clr);
   ObjectSetInteger(0,name,OBJPROP_ZORDER,10050);
   ObjectSetInteger(0,name,OBJPROP_BACK,false);
   ObjectSetInteger(0,name,OBJPROP_FONTSIZE,size);
   ObjectSetString(0,name,OBJPROP_FONT,"Arial");
   ObjectSetString(0,name,OBJPROP_TEXT,value);
   ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
}
void powerDashboardBox(string name,int x,int y,int w,int h,color fill,color edge){
   if(ObjectFind(0,name)<0)ObjectCreate(0,name,OBJ_RECTANGLE_LABEL,0,0,0);
   ObjectSetInteger(0,name,OBJPROP_CORNER,CORNER_LEFT_UPPER);
   ObjectSetInteger(0,name,OBJPROP_XDISTANCE,x);
   ObjectSetInteger(0,name,OBJPROP_YDISTANCE,y);
   ObjectSetInteger(0,name,OBJPROP_XSIZE,w);
   ObjectSetInteger(0,name,OBJPROP_YSIZE,h);
   ObjectSetInteger(0,name,OBJPROP_BGCOLOR,fill);
   ObjectSetInteger(0,name,OBJPROP_COLOR,edge);
   ObjectSetInteger(0,name,OBJPROP_ZORDER,2147483647);
   ObjectSetInteger(0,name,OBJPROP_BORDER_COLOR,edge);
   ObjectSetInteger(0,name,OBJPROP_BORDER_TYPE,BORDER_FLAT);
   ObjectSetInteger(0,name,OBJPROP_BACK,false);
   ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
}
bool powerAlgoTradingEnabled(){
   return (bool)TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) &&
          (bool)MQLInfoInteger(MQL_TRADE_ALLOWED);
}
int powerLiveCandleDirection(string symbol,ENUM_TIMEFRAMES timeframe){
   MqlRates current[];
   ArraySetAsSeries(current,true);
   if(CopyRates(symbol,timeframe,0,1,current)!=1)return 0;
   if(current[0].close>current[0].open)return 1;
   if(current[0].close<current[0].open)return -1;
   return 0;
}
long powerDashboardCurrentTickVolume(string symbol,ENUM_TIMEFRAMES timeframe){
   MqlRates current[];
   ArraySetAsSeries(current,true);
   if(CopyRates(symbol,timeframe,0,1,current)!=1)return 0;
   return current[0].tick_volume;
}
void powerDashboardCandleCard(string symbol,ENUM_TIMEFRAMES timeframe,string tfName,
                               int x,int y,long maxVolume,color bull,color bear,color neutral,
                               color card,color edge){
   string base=RAYYAN_DASH_PREFIX+"MTF_"+tfName+"_";
   powerDashboardBox(base+"CARD",x,y,94,84,card,edge);
   MqlRates current[];
   ArraySetAsSeries(current,true);
   if(CopyRates(symbol,timeframe,0,1,current)!=1){
      powerDashboardLabel(base+"TITLE",tfName,x+7,y+3,neutral,8);
      powerDashboardLabel(base+"WAIT","WAIT DATA",x+12,y+35,neutral,7);
      ObjectDelete(0,base+"DIR"); ObjectDelete(0,base+"OPEN"); ObjectDelete(0,base+"WICK");
      ObjectDelete(0,base+"BODY"); ObjectDelete(0,base+"VOLBG");
      ObjectDelete(0,base+"VOL");
      return;
   }

   double candleOpen=current[0].open;
   double candleClose=current[0].close;
   double candleHigh=current[0].high;
   double candleLow=current[0].low;
   double point=SymbolInfoDouble(symbol,SYMBOL_POINT);
   if(point<=0.0)point=0.00001;
   double rawRange=candleHigh-candleLow;
   if(rawRange<point)rawRange=point*10.0;
   // Auto-fit the complete wick range with padding, so long candles never clip.
   double padding=MathMax(rawRange*0.18,point*2.0);
   double scaleLow=candleLow-padding;
   double scaleHigh=candleHigh+padding;
   double scaleRange=scaleHigh-scaleLow;
   if(scaleRange<=0.0)scaleRange=point*10.0;

   int plotTop=y+22;
   int plotBottom=y+54;
   int plotHeight=plotBottom-plotTop;
   int yHigh=plotBottom-(int)MathRound((candleHigh-scaleLow)/scaleRange*plotHeight);
   int yLow=plotBottom-(int)MathRound((candleLow-scaleLow)/scaleRange*plotHeight);
   int yOpen=plotBottom-(int)MathRound((candleOpen-scaleLow)/scaleRange*plotHeight);
   int yClose=plotBottom-(int)MathRound((candleClose-scaleLow)/scaleRange*plotHeight);
   yHigh=(int)MathMax(plotTop,MathMin(plotBottom,yHigh));
   yLow=(int)MathMax(plotTop,MathMin(plotBottom,yLow));
   yOpen=(int)MathMax(plotTop,MathMin(plotBottom,yOpen));
   yClose=(int)MathMax(plotTop,MathMin(plotBottom,yClose));

   int direction=(candleClose>candleOpen?1:(candleClose<candleOpen?-1:0));
   color candleColor=(direction>0?bull:(direction<0?bear:neutral));
   // Timeframe and live candle direction share one horizontal header row.
   // This frees vertical room for a taller, easier-to-read candle plot.
   powerDashboardLabel(base+"TITLE",tfName,x+6,y+6,candleColor,8);
   string directionText=(direction>0?"↑ BULLISH":(direction<0?"↓ BEARISH":"— DOJI"));
   powerDashboardLabel(base+"DIR",directionText,x+28,y+6,candleColor,7);

   // The horizontal OPEN guide is colored by the live candle direction.
   powerDashboardBox(base+"OPEN",x+17,yOpen,56,1,candleColor,candleColor);
   powerDashboardLabel(base+"OPENMARK","O",x+7,yOpen-5,candleColor,6);

   int wickTop=(int)MathMin(yHigh,yLow);
   int wickHeight=(int)MathMax(1,MathAbs(yLow-yHigh)+1);
   powerDashboardBox(base+"WICK",x+44,wickTop,2,wickHeight,candleColor,candleColor);
   int bodyTop=(int)MathMin(yOpen,yClose);
   int bodyHeight=(int)MathMax(2,MathAbs(yClose-yOpen));
   powerDashboardBox(base+"BODY",x+39,bodyTop,12,bodyHeight,candleColor,candleColor);

   long tickVolume=current[0].tick_volume;
   powerDashboardLabel(base+"TV","TV "+(string)tickVolume,x+7,y+56,C'190,205,220',7);
   powerDashboardBox(base+"VOLBG",x+19,y+70,52,6,C'48,59,75',C'48,59,75');
   int volumeWidth=(maxVolume>0?(int)MathRound(52.0*(double)tickVolume/(double)maxVolume):1);
   volumeWidth=(int)MathMax(1,MathMin(52,volumeWidth));
   powerDashboardBox(base+"VOL",x+19,y+70,volumeWidth,6,candleColor,candleColor);
}
void powerDashboardDelete(){
   ObjectsDeleteAll(0,RAYYAN_DASH_PREFIX);
}
void powerDashboardStats(string symbol,int &entries,int &wins,int &losses,double &totalProfit,double &totalLoss){
   entries=0;wins=0;losses=0;totalProfit=0.0;totalLoss=0.0;
   if(!powerSessionActive||powerSessionStart<=0)return;
   int symbolIndex=-1;for(int n=0;n<ArraySize(powerSymbols);n++)if(powerSymbols[n]==symbol){symbolIndex=n;break;}
   uint nowMs=GetTickCount();
   if(symbolIndex>=0&&powerDashboardStatsCalcMs[symbolIndex]>0&&
      powerDashboardStatsSession[symbolIndex]==powerSessionStart&&
      (uint)(nowMs-powerDashboardStatsCalcMs[symbolIndex])<1000){
      entries=powerDashboardStatsEntries[symbolIndex];wins=powerDashboardStatsWins[symbolIndex];
      losses=powerDashboardStatsLosses[symbolIndex];totalProfit=powerDashboardStatsProfit[symbolIndex];
      totalLoss=powerDashboardStatsLoss[symbolIndex];return;
   }
   if(!HistorySelect(powerSessionStart,TimeCurrent()))return;
   ulong positionIds[];double positionNet[];bool positionHasExit[],positionStillOpen[];
   for(int i=0;i<HistoryDealsTotal();i++){
      ulong deal=HistoryDealGetTicket(i);
      if(deal==0||HistoryDealGetString(deal,DEAL_SYMBOL)!=symbol)continue;
      ulong pid=(ulong)HistoryDealGetInteger(deal,DEAL_POSITION_ID);
      string sessionKey="PW_SID_"+(string)pid;
      if(!GlobalVariableCheck(sessionKey)||(datetime)GlobalVariableGet(sessionKey)!=powerSessionStart)continue;
      ENUM_DEAL_ENTRY entry=(ENUM_DEAL_ENTRY)HistoryDealGetInteger(deal,DEAL_ENTRY);
      int idx=-1;for(int p=0;p<ArraySize(positionIds);p++)if(positionIds[p]==pid){idx=p;break;}
      if(idx<0){idx=ArraySize(positionIds);ArrayResize(positionIds,idx+1);ArrayResize(positionNet,idx+1);
         ArrayResize(positionHasExit,idx+1);ArrayResize(positionStillOpen,idx+1);
         positionIds[idx]=pid;positionNet[idx]=0.0;positionHasExit[idx]=false;positionStillOpen[idx]=false;}
      positionNet[idx]+=HistoryDealGetDouble(deal,DEAL_PROFIT)+HistoryDealGetDouble(deal,DEAL_SWAP)+
                        HistoryDealGetDouble(deal,DEAL_COMMISSION)+HistoryDealGetDouble(deal,DEAL_FEE);
      if(entry==DEAL_ENTRY_IN||entry==DEAL_ENTRY_INOUT)entries++;
      if(entry==DEAL_ENTRY_OUT||entry==DEAL_ENTRY_OUT_BY||entry==DEAL_ENTRY_INOUT)positionHasExit[idx]=true;
   }
   for(int p=PositionsTotal()-1;p>=0;p--){ulong ticket=PositionGetTicket(p);
      if(ticket==0||!PositionSelectByTicket(ticket)||(long)PositionGetInteger(POSITION_MAGIC)!=POWERFULL_MAGIC||
         PositionGetString(POSITION_SYMBOL)!=symbol)continue;
      ulong pid=(ulong)PositionGetInteger(POSITION_IDENTIFIER);
      for(int q=0;q<ArraySize(positionIds);q++)if(positionIds[q]==pid){positionStillOpen[q]=true;break;}}
   for(int q=0;q<ArraySize(positionIds);q++){if(!positionHasExit[q]||positionStillOpen[q])continue;
      if(positionNet[q]>0.0){wins++;totalProfit+=positionNet[q];}
      else if(positionNet[q]<0.0){losses++;totalLoss+=positionNet[q];}}
   if(symbolIndex>=0){powerDashboardStatsCalcMs[symbolIndex]=nowMs;powerDashboardStatsSession[symbolIndex]=powerSessionStart;
      powerDashboardStatsEntries[symbolIndex]=entries;powerDashboardStatsWins[symbolIndex]=wins;
      powerDashboardStatsLosses[symbolIndex]=losses;powerDashboardStatsProfit[symbolIndex]=totalProfit;
      powerDashboardStatsLoss[symbolIndex]=totalLoss;}
}
string powerDashboardDirectionText(int direction){
   if(direction>0)return "↑ BULLISH";
   if(direction<0)return "↓ BEARISH";
   return "— NEUTRAL";
}
void powerDashboardOpenPositions(string symbol,color bull,color bear,color neutral){
   int row=0;
   for(int i=PositionsTotal()-1;i>=0&&row<5;i--){
      ulong ticket=PositionGetTicket(i);
      if(ticket==0)continue;
      if((long)PositionGetInteger(POSITION_MAGIC)!=POWERFULL_MAGIC)continue;
      if(PositionGetString(POSITION_SYMBOL)!=symbol)continue;
      ENUM_POSITION_TYPE side=(ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
      double volume=PositionGetDouble(POSITION_VOLUME);
      double entry=PositionGetDouble(POSITION_PRICE_OPEN);
      double net=PositionGetDouble(POSITION_PROFIT); // Match MT5 Trade-tab Profit column exactly.
      string sideText=(side==POSITION_TYPE_BUY?"↑ BUY":"↓ SELL");
      string line=sideText+"  "+DoubleToString(volume,2)+"  @ "+DoubleToString(entry,(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS))+
                  "   "+(net>=0?"+":"")+DoubleToString(net,2);
      color lineColor=(net>0?bull:(net<0?bear:neutral));
      powerDashboardLabel(RAYYAN_DASH_PREFIX+"OPEN"+IntegerToString(row),line,27,397+row*15,lineColor,8);
      row++;
   }
   for(int j=row;j<5;j++)ObjectDelete(0,RAYYAN_DASH_PREFIX+"OPEN"+IntegerToString(j));
   if(row==0)powerDashboardLabel(RAYYAN_DASH_PREFIX+"OPEN0","No open POWERFULL positions",27,397,neutral,8);
}
int powerDashboardCachedSwingStructure(string symbol,ENUM_TIMEFRAMES tf){
   int symbolIndex=-1;
   for(int i=0;i<ArraySize(powerSymbols);i++)if(powerSymbols[i]==symbol){symbolIndex=i;break;}
   if(symbolIndex<0)return powerConfirmedSwingStructure(symbol,tf);
   int tfIndex=(tf==PERIOD_H4?0:(tf==PERIOD_H1?1:(tf==PERIOD_M15?2:(tf==PERIOD_M5?3:-1))));
   if(tfIndex<0)return powerConfirmedSwingStructure(symbol,tf);
   datetime currentBar=iTime(symbol,tf,0);
   if(currentBar<=0)return 0;
   if(powerDashboardStructureBar[symbolIndex][tfIndex]!=currentBar){
      powerDashboardStructureValue[symbolIndex][tfIndex]=powerConfirmedSwingStructure(symbol,tf);
      powerDashboardStructureBar[symbolIndex][tfIndex]=currentBar;
   }
   return powerDashboardStructureValue[symbolIndex][tfIndex];
}
void powerDashboardRefresh(bool force=false){
   if(!StandaloneD1Mode)return;
   uint now=GetTickCount();
   // Dashboard is presentation-only. Refresh at 100 ms, never on the trade tick path.
   if(!force&&powerDashboardLastMs>0&&(uint)(now-powerDashboardLastMs)<100)return;
   powerDashboardLastMs=now;
   string symbol=(StringLen(StandaloneSymbol)>0?StandaloneSymbol:_Symbol);
   bool algoOn=powerAlgoTradingEnabled();
   int entries=0,wins=0,losses=0;
   double totalProfit=0.0,totalLoss=0.0;
   // Session statistics are independent of the Algo Trading switch.
   // Turning automation OFF must not blank already recorded session results.
   powerDashboardStats(symbol,entries,wins,losses,totalProfit,totalLoss);
   int closed=wins+losses;
   double winrate=(closed>0?100.0*(double)wins/(double)closed:0.0);

   // M15/H1/H4 direction is shown on each actual forming candle card.
   color bull=C'35,190,115',bear=C'235,82,82',neutral=C'165,175,190';
   color panel=C'10,16,27',card=C'25,35,50',edge=C'65,82,105';
   color statusColor=(algoOn?bull:C'245,170,85');

   // Solid foreground panel masks all chart candles and objects behind the dashboard.
   powerDashboardBox(RAYYAN_DASH_PREFIX+"BG",8,18,306,590,panel,C'83,101,125');
   ObjectSetInteger(0,RAYYAN_DASH_PREFIX+"BG",OBJPROP_BACK,false);
   ObjectSetInteger(0,RAYYAN_DASH_PREFIX+"BG",OBJPROP_ZORDER,2147483647);
   powerDashboardLabel(RAYYAN_DASH_PREFIX+"TITLE","RAYYAN  /  POWERFULL",19,27,clrWhite,11);
   powerDashboardLabel(RAYYAN_DASH_PREFIX+"SYMBOL",symbol,19,47,C'175,195,220',8);
   MqlTick dashTick={0}; string quoteText="PRICE WAITING";
   int quoteDigits=(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS);
   int m15Direction=powerLiveCandleDirection(symbol,PERIOD_M15);
   color quoteColor=(m15Direction>0?bull:(m15Direction<0?bear:neutral));
   bool haveDashTick=SymbolInfoTick(symbol,dashTick)&&dashTick.bid>0.0&&dashTick.ask>=dashTick.bid;
   // Always display the newest executable-side market quote (Bid), not a cached candle close.
   // Its color follows the live direction of the current M15 candle.
   if(haveDashTick)quoteText=DoubleToString(dashTick.bid,quoteDigits);
   powerDashboardLabel(RAYYAN_DASH_PREFIX+"QUOTE",quoteText,202,59,quoteColor,15);
   // Actual live spread is display-only: current Ask minus current Bid in broker points.
   double spreadPoints=0.0;
   string spreadText="SPREAD WAITING";
   double pointSize=SymbolInfoDouble(symbol,SYMBOL_POINT);
   if(haveDashTick&&pointSize>0.0){
      spreadPoints=(dashTick.ask-dashTick.bid)/pointSize;
      spreadText="SPREAD  "+DoubleToString(spreadPoints,1)+" pts";
   }
   powerDashboardLabel(RAYYAN_DASH_PREFIX+"SPREAD",spreadText,202,78,C'185,200,220',8);
   ObjectSetString(0,RAYYAN_DASH_PREFIX+"QUOTE",OBJPROP_FONT,"Arial Bold");
   powerDashboardBox(RAYYAN_DASH_PREFIX+"STATUSBOX",202,25,100,27,
      (algoOn?C'24,74,58':C'83,56,34'),statusColor);
   powerDashboardLabel(RAYYAN_DASH_PREFIX+"STATUS",(algoOn?"●  ALGO ON":"●  ALGO OFF"),211,32,statusColor,9);

   // Replace the old direction tiles with the actual M15/H1/H4 forming candles.
   ObjectDelete(0,RAYYAN_DASH_PREFIX+"TRENDHEAD");
   ObjectDelete(0,RAYYAN_DASH_PREFIX+"M15BOX"); ObjectDelete(0,RAYYAN_DASH_PREFIX+"H1BOX"); ObjectDelete(0,RAYYAN_DASH_PREFIX+"H4BOX");
   ObjectDelete(0,RAYYAN_DASH_PREFIX+"M15"); ObjectDelete(0,RAYYAN_DASH_PREFIX+"H1"); ObjectDelete(0,RAYYAN_DASH_PREFIX+"H4");
   powerDashboardLabel(RAYYAN_DASH_PREFIX+"MTFHEAD","LIVE ACTUAL CANDLES",19,80,C'185,200,220',8);
   long volumeM15=powerDashboardCurrentTickVolume(symbol,PERIOD_M15);
   long volumeH1=powerDashboardCurrentTickVolume(symbol,PERIOD_H1);
   long volumeH4=powerDashboardCurrentTickVolume(symbol,PERIOD_H4);
   long maxLiveVolume=volumeM15;
   if(volumeH1>maxLiveVolume)maxLiveVolume=volumeH1;
   if(volumeH4>maxLiveVolume)maxLiveVolume=volumeH4;
   powerDashboardCandleCard(symbol,PERIOD_M15,"M15",15,94,maxLiveVolume,bull,bear,neutral,card,edge);
   powerDashboardCandleCard(symbol,PERIOD_H1,"H1",110,94,maxLiveVolume,bull,bear,neutral,card,edge);
   powerDashboardCandleCard(symbol,PERIOD_H4,"H4",205,94,maxLiveVolume,bull,bear,neutral,card,edge);

   int h4Swing=powerDashboardCachedSwingStructure(symbol,PERIOD_H4);
   int h1Swing=powerDashboardCachedSwingStructure(symbol,PERIOD_H1);
   int m15Swing=powerDashboardCachedSwingStructure(symbol,PERIOD_M15);
   string structureSummary="SWING H4 "+(h4Swing>0?"BULL":(h4Swing<0?"BEAR":"MIXED"))+
      " | H1 "+(h1Swing>0?"BULL":(h1Swing<0?"BEAR":"MIXED"))+
      " | M15 "+(m15Swing>0?"BULL":(m15Swing<0?"BEAR":"MIXED"));
   color structureColor=(h4Swing!=0&&h4Swing==h1Swing?(h4Swing>0?bull:bear):neutral);
   powerDashboardLabel(RAYYAN_DASH_PREFIX+"STRUCTURE",structureSummary,19,180,structureColor,7);


   powerDashboardLabel(RAYYAN_DASH_PREFIX+"STATHEAD","SESSION PERFORMANCE",19,190,C'185,200,220',8);
   powerDashboardBox(RAYYAN_DASH_PREFIX+"WINRATEBOX",18,205,138,51,card,edge);
   powerDashboardBox(RAYYAN_DASH_PREFIX+"WINBOX",164,205,65,51,card,edge);
   powerDashboardBox(RAYYAN_DASH_PREFIX+"LOSSBOX",237,205,63,51,card,edge);
   powerDashboardLabel(RAYYAN_DASH_PREFIX+"WINRATE","WINRATE",27,213,C'185,200,220',8);
   powerDashboardLabel(RAYYAN_DASH_PREFIX+"WINRATEVAL",DoubleToString(winrate,2)+"%",27,228,(closed>0?bull:neutral),14);
   powerDashboardLabel(RAYYAN_DASH_PREFIX+"WINS","WIN",174,213,C'185,200,220',8);
   powerDashboardLabel(RAYYAN_DASH_PREFIX+"WINSVAL",IntegerToString(wins),174,229,bull,13);
   powerDashboardLabel(RAYYAN_DASH_PREFIX+"LOSSES","LOSS",246,213,C'185,200,220',8);
   powerDashboardLabel(RAYYAN_DASH_PREFIX+"LOSSESVAL",IntegerToString(losses),246,229,bear,13);

   powerDashboardBox(RAYYAN_DASH_PREFIX+"ENTRYBOX",18,265,138,43,card,edge);
   powerDashboardBox(RAYYAN_DASH_PREFIX+"CLOSEDBOX",164,265,136,43,card,edge);
   powerDashboardLabel(RAYYAN_DASH_PREFIX+"ENTRIES","TOTAL ENTRY",27,272,C'185,200,220',8);
   powerDashboardLabel(RAYYAN_DASH_PREFIX+"ENTRIESVAL",IntegerToString(entries),27,286,clrWhite,12);
   powerDashboardLabel(RAYYAN_DASH_PREFIX+"CLOSED","CLOSED TRADES",173,272,C'185,200,220',8);
   powerDashboardLabel(RAYYAN_DASH_PREFIX+"CLOSEDVAL",IntegerToString(closed),173,286,clrWhite,12);

   powerDashboardBox(RAYYAN_DASH_PREFIX+"PROFITBOX",18,317,138,43,C'24,61,51',C'52,125,94');
   powerDashboardBox(RAYYAN_DASH_PREFIX+"LOSSVALBOX",164,317,136,43,C'69,39,45',C'143,69,78');
   powerDashboardLabel(RAYYAN_DASH_PREFIX+"PROFIT","TOTAL PROFIT",27,324,C'185,220,200',9);
   powerDashboardLabel(RAYYAN_DASH_PREFIX+"PROFITVAL",DoubleToString(totalProfit,2),27,338,bull,13);
   powerDashboardLabel(RAYYAN_DASH_PREFIX+"LOSS","TOTAL LOSS",173,324,C'230,190,195',9);
   powerDashboardLabel(RAYYAN_DASH_PREFIX+"LOSSVAL",DoubleToString(totalLoss,2),173,338,bear,13);

   ObjectDelete(0,RAYYAN_DASH_PREFIX+"REFRESH");
   powerDashboardLabel(RAYYAN_DASH_PREFIX+"OPENHEAD","RUNNING ENTRY  /  OPEN POSITIONS",19,373,C'185,200,220',8);
   powerDashboardOpenPositions(symbol,bull,bear,neutral);

   // Live floating P/L and layer count are read directly from MT5 positions.
   int openLayers=0;
   double floatingNet=0.0,peakFloatingNet=0.0;
   for(int p=PositionsTotal()-1;p>=0;p--){
      ulong ticket=PositionGetTicket(p);
      if(ticket==0)continue;
      if((long)PositionGetInteger(POSITION_MAGIC)!=POWERFULL_MAGIC)continue;
      if(PositionGetString(POSITION_SYMBOL)!=symbol)continue;
      openLayers++;
      // Dashboard values are read live; refresh throttle is 50 ms on ticks and 100 ms on timer.
      // Swap/commission remain separate from the MT5 Profit field and report net.
      floatingNet+=PositionGetDouble(POSITION_PROFIT); // Exact MT5 Trade-tab Profit field.
      string peakKey="PW_PEAK_NET_"+IntegerToString((long)ticket);
      if(GlobalVariableCheck(peakKey))peakFloatingNet+=GlobalVariableGet(peakKey);
   }
   string layerName=RAYYAN_DASH_PREFIX+"LAYERS_TOP_RIGHT";
   if(ObjectFind(0,layerName)<0)ObjectCreate(0,layerName,OBJ_LABEL,0,0,0);
   ObjectSetInteger(0,layerName,OBJPROP_CORNER,CORNER_RIGHT_UPPER);
   ObjectSetInteger(0,layerName,OBJPROP_XDISTANCE,18);
   ObjectSetInteger(0,layerName,OBJPROP_YDISTANCE,18);
   ObjectSetInteger(0,layerName,OBJPROP_COLOR,clrWhite);
   ObjectSetInteger(0,layerName,OBJPROP_FONTSIZE,12);
   ObjectSetInteger(0,layerName,OBJPROP_ZORDER,10050);
   ObjectSetInteger(0,layerName,OBJPROP_BACK,false);
   ObjectSetString(0,layerName,OBJPROP_FONT,"Arial Bold");
   ObjectSetString(0,layerName,OBJPROP_TEXT,"OPEN LAYERS  "+IntegerToString(openLayers)+"/"+IntegerToString(MathMax(1,StandaloneMaxLayers)));
   ObjectSetInteger(0,layerName,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,layerName,OBJPROP_HIDDEN,true);

   powerDashboardBox(RAYYAN_DASH_PREFIX+"FLOATBOX",18,478,282,42,
      (floatingNet>=0?C'24,61,51':C'69,39,45'),(floatingNet>=0?C'52,125,94':C'143,69,78'));
   powerDashboardLabel(RAYYAN_DASH_PREFIX+"FLOATHEAD","LIVE FLOAT P/L (MT5)",27,481,C'220,225,235',8);
   powerDashboardLabel(RAYYAN_DASH_PREFIX+"FLOATVALUE",
      (floatingNet>=0?"+":"")+DoubleToString(floatingNet,2),27,493,
      (floatingNet>0?bull:(floatingNet<0?bear:neutral)),17);
   powerDashboardLabel(RAYYAN_DASH_PREFIX+"PEAKHEAD","SUM OF TICKET PEAKS",182,481,C'220,225,235',8);
   powerDashboardLabel(RAYYAN_DASH_PREFIX+"PEAKVALUE",
      (peakFloatingNet>=0?"+":"")+DoubleToString(peakFloatingNet,2),182,495,
      (peakFloatingNet>0?bull:(peakFloatingNet<0?bear:neutral)),13);

   // The three live candle cards are displayed at the top of the dashboard.

   ObjectDelete(0,RAYYAN_DASH_PREFIX+"M5RING");
   ObjectDelete(0,RAYYAN_DASH_PREFIX+"M5CLOCK");
   powerDashboardNeedsRefresh=false;
   ChartRedraw(0);
}
int OnInit(){
   // Remove legacy chart-attached EMA/MA indicators and old Rayyan EMA objects.
   // The EA below is the sole owner of the two colored EMA curves.
   cleanupDuplicateEmaLayers();
   hEma50=iMA(_Symbol,_Period,50,0,MODE_EMA,PRICE_CLOSE);
   hEma200=iMA(_Symbol,_Period,200,0,MODE_EMA,PRICE_CLOSE);
   if(StandaloneD1Mode){
      powerSessionRefresh();
      string directSymbol=(StringLen(StandaloneSymbol)>0?StandaloneSymbol:_Symbol);
      powerSymbols[0]=directSymbol; powerSymbols[1]=""; powerSymbols[2]="";
      if(!SymbolSelect(directSymbol,true)){
         Print("D1 STANDALONE CONFIG ERROR: symbol unavailable: ",directSymbol);
         return(INIT_FAILED);
      }
      powerCfg[0].enabled=(StandaloneLot>0.0&&PowerfullStopLossPips>0.0&&StandalonePipSize>0.0
          &&StandaloneMaxLayers>=1&&StandaloneMaxLayers<=5);
      powerCfg[0].lot=StandaloneLot;
      powerCfg[0].pipSize=StandalonePipSize;
      powerCfg[0].stopPips=PowerfullStopLossPips;
      powerCfg[0].lotStep=SymbolInfoDouble(directSymbol,SYMBOL_VOLUME_STEP);
      powerCfg[0].usePointStops=false;
      powerCfg[0].slEntry1Points=0;
      powerCfg[0].slEntry2Points=0;
      powerCfg[0].maxLayers=StandaloneMaxLayers;
      powerCfg[0].minProfitLockPoints=5;
      powerCfg[0].minHoldCandles=0;
      powerCfg[0].reason=(powerCfg[0].enabled?"STANDALONE_READY":"STANDALONE_CONFIG_INVALID");
      powerConfigReceivedMs[0]=1;
      if(EnableEAReports)FolderCreate(POWERFULL_REPORT_DIR);
      // Session reports are generated only inside the active Algo Trading session.
      int symbolDigits=(int)SymbolInfoInteger(directSymbol,SYMBOL_DIGITS);
      double symbolPoint=SymbolInfoDouble(directSymbol,SYMBOL_POINT);
      Print("D1 STANDALONE MODE symbol=",directSymbol," lot=",DoubleToString(StandaloneLot,2),
         " Digits=",symbolDigits," Point=",DoubleToString(symbolPoint,symbolDigits+2),
         " PIP_SIZE=",DoubleToString(StandalonePipSize,8),
          " SL_PIPS_per_position=",DoubleToString(PowerfullStopLossPips,2),
          " maxLayers=",StandaloneMaxLayers," enabled=",powerCfg[0].enabled,
          " reports=",(EnableEAReports?"ON":"OFF"),
          " | SL uses fixed PIP price distance");
   }else{
      for(int i=0;i<ArraySize(powerSymbols);i++){
         if(powerSymbols[i]=="")continue;
         if(SymbolSelect(powerSymbols[i],true))
            powerAtrHandles[i]=iATR(powerSymbols[i],PERIOD_M5,14);
         if(powerAtrHandles[i]==INVALID_HANDLE)
            Print("POWERFULL ATR HANDLE WARNING symbol=",powerSymbols[i]," error=",GetLastError());
      }
   }
   if(hEma50==INVALID_HANDLE || hEma200==INVALID_HANDLE)
      Print("RAYYAN4 INDICATOR WARNING EMA handles=",hEma50,",",hEma200);
   // Match Android CandleChartView exactly: bull RGB(34,197,94), bear RGB(239,68,68).
   ChartSetInteger(0,CHART_MODE,CHART_CANDLES);
   ChartSetInteger(0,CHART_COLOR_CANDLE_BULL,C'34,197,94');
   ChartSetInteger(0,CHART_COLOR_CANDLE_BEAR,C'239,68,68');
   ChartSetInteger(0,CHART_COLOR_CHART_UP,C'34,197,94');
   ChartSetInteger(0,CHART_COLOR_CHART_DOWN,C'239,68,68');
   ChartSetInteger(0,CHART_FOREGROUND,false);
   // Hide historical deal arrows and connecting trade-history lines on this chart.
   // Keep CHART_SHOW_TRADE_LEVELS unchanged so live positions and their SL/TP remain visible.
   if(!ChartSetInteger(0,CHART_SHOW_TRADE_HISTORY,false))
      Print("RAYYAN CHART WARNING: failed to hide historical trade markers, error=",GetLastError());
   ChartSetInteger(0,CHART_AUTOSCROLL,true);
   ChartSetInteger(0,CHART_SHIFT,false);
   ChartSetInteger(0,CHART_SCALE,4);
   applyAll();
   if(!EventSetMillisecondTimer(50)) EventSetTimer(MathMax(1,PollSeconds));
   if(StandaloneD1Mode) Print("RAYYAN D1 STANDALONE READY: no Gateway/WebRequest calls will be made.");
   else Print("RAYYAN4 START Gateway=",GatewayUrl," Symbol=",AllowedSymbol,
         " trade queue=/next indicator queue=/indicator_next");
   if(StandaloneD1Mode){if(EnableEAReports)FolderCreate(POWERFULL_REPORT_DIR);powerSessionRefresh();}
   return(INIT_SUCCEEDED);
}
void OnDeinit(const int r){
   EventKillTimer();
   ObjectDelete(0,"RAYYAN_MT5_BAR_TIMER");
   for(int oi=ObjectsTotal(0,0,-1)-1;oi>=0;oi--){
      string on=ObjectName(0,oi,0,-1);
      if(StringFind(on,"RAYYAN_TREND_TP25_")==0)ObjectDelete(0,on);
   }
   ObjectDelete(0,RAYYAN_DASH_PREFIX+"M5RING");
   ObjectDelete(0,RAYYAN_DASH_PREFIX+"M5CLOCK");
   ObjectDelete(0,RAYYAN_DASH_PREFIX+"REFRESH");
   ObjectDelete(0,"RAYYAN8_SR_RESISTANCE");
   ObjectDelete(0,"RAYYAN8_SR_SUPPORT");
   for(int srObj=ObjectsTotal(0,0,-1)-1;srObj>=0;srObj--){
      string srObjName=ObjectName(0,srObj,0,-1);
      if(StringFind(srObjName,"RAYYAN_DYNAMIC_SR_")==0)ObjectDelete(0,srObjName);
   }
   ObjectDelete(0,"RAYYAN8_FIBO");
   deleteEmaSegments("RAYYAN_EMA50_SEG_");
   deleteEmaSegments("RAYYAN_EMA200_SEG_");
   if(hEma50!=INVALID_HANDLE)IndicatorRelease(hEma50);
   if(hEma200!=INVALID_HANDLE)IndicatorRelease(hEma200);
   for(int i=0;i<ArraySize(powerAtrHandles);i++){
      if(powerAtrHandles[i]!=INVALID_HANDLE){
         IndicatorRelease(powerAtrHandles[i]);
         powerAtrHandles[i]=INVALID_HANDLE;
      }
   }
}
void OnTick(){
   if(StandaloneD1Mode)powerSessionRefresh(); // Additional state poll between timer events.
   // PRIORITY: process the live MT5 quote and POWERFULL entry/position path first.
   // Dashboard, chart-object cleanup and visual-analysis work are timer-only.
   if(!StandaloneD1Mode) manageTP2RetraceProtection(); // Standalone mode manages D1 positions only.
   managePowerfullAllMarkets(false);
}

void OnTimer(){
   if(StandaloneD1Mode){
      // Trading management always runs first; presentation never gates entry/exit checks.
      managePowerfullAllMarkets(false);
      uint uiNow=GetTickCount();
      // Poll Algo Trading state on every 50 ms timer event; do not miss quick OFF/ON transitions.
      powerSessionRefresh();
      // Refresh the dashboard independently and before expensive visual overlays.
      powerDashboardRefresh(powerDashboardNeedsRefresh);
      // Legacy TP drawings are removed once only; no full chart-object scan on every tick.
      powerUpdateTrailingTPChart();
      // Visual analysis is throttled separately and cannot delay the dashboard every timer pass.
      if(powerLastHarmonicRefreshMs==0 || (uint)(uiNow-powerLastHarmonicRefreshMs)>=2000){
         powerLastHarmonicRefreshMs=uiNow;
         updateHarmonicOverlay();
      }
      if(powerLastFiboRefreshMs==0 || (uint)(uiNow-powerLastFiboRefreshMs)>=2000){
         powerLastFiboRefreshMs=uiNow;
         updateFibo();
      }
      return;
   }
   // Fast quote path: publish changed MT5 ticks without waiting for the OHLC batch.
   // The publisher throttles requests and sends only symbols whose tick changed.
   uint nowMs=GetTickCount();
   publishMarketQuotes();
   // Legacy gateway/chart work still runs only at PollSeconds cadence.
   uint legacyInterval=(uint)MathMax(1,PollSeconds)*1000;
   if(powerLastLegacyTimerMs==0 || (uint)(nowMs-powerLastLegacyTimerMs)>=legacyInterval){
      powerLastLegacyTimerMs=nowMs;
      manageTP2RetraceProtection();
      processTradeQueue();
      publishOrderState();
      publishMarketQuotes();
      publishNativeChartBars();
      processIndicatorQueue();
      // Screenshot mirroring disabled: native CopyRates OHLC is the chart source.
   }
   // POWERFULL still evaluates fresh ticks in OnTick; this timer only handles housekeeping/config.
   managePowerfullAllMarkets(true);
   powerUpdateTrailingTPChart();
}

void processTradeQueue(){
   int code=-1;
   string cmd="",transportDetail="";
   ResetLastError();
   bool received=gatewayGet("/next",code,cmd,transportDetail);

   if(!received || code!=200){
      if(TimeCurrent()-lastDiag>=10){
         lastDiag=TimeCurrent();
         Print("RAYYAN4 GATEWAY HTTP ERROR transport=",received,
               " code=",code," err=",GetLastError()," detail=",transportDetail,
               " gateway=",GatewayUrl);
      }
      return;
   }

   if(StringLen(cmd)<5){
      if(TimeCurrent()-lastDiag>=10){
         lastDiag=TimeCurrent();
         Print("RAYYAN4 GATEWAY OK - waiting for command");
      }
      return;
   }

   string id=field(cmd,"id");
   if(id=="")return;
   // A trade is sent once; until ACK is confirmed, retry ACK only, never place it twice.
   if(pendingAckId!=""){
      if(sendAck(pendingAckId,pendingAckResult,pendingAckDetail)){
         lastId=pendingAckId;
         pendingAckId=""; pendingAckResult=""; pendingAckDetail="";
      }else return;
      if(id==lastId)return;
   }
   if(id==lastId)return;

   string type=field(cmd,"type");
   string side=field(cmd,"side");

   // Isolated additive path: cancel only the exact still-pending Rayyan LIMIT
   // identified by both ticket and its unique R4-<original-id> order comment.
   // No new order is sent by this command.
   if(type=="CANCEL"){
      string targetId=field(cmd,"targetId");
      ulong cancelTicket=(ulong)StringToInteger(field(cmd,"ticket"));
      string expectedComment="R4-"+targetId;
      string cancelResult="CANCEL_FAILED";
      string cancelDetail="Pending order not found or identity mismatch; no replacement permitted";
      trackedOrderId=targetId;
      if(DemoOnly && AccountInfoInteger(ACCOUNT_TRADE_MODE)!=ACCOUNT_TRADE_MODE_DEMO){
         cancelResult="NOT_DEMO";
         cancelDetail="DemoOnly guard blocked order cancellation outside demo account";
      }else if(targetId!="" && cancelTicket>0 && OrderSelect(cancelTicket)){
         string orderComment=OrderGetString(ORDER_COMMENT);
         ENUM_ORDER_TYPE orderType=(ENUM_ORDER_TYPE)OrderGetInteger(ORDER_TYPE);
         long orderMagic=OrderGetInteger(ORDER_MAGIC);
         bool correctSide=(orderType==ORDER_TYPE_BUY_LIMIT || orderType==ORDER_TYPE_SELL_LIMIT)
            && orderMagic==RAYYAN_MAGIC;
         if(orderComment==expectedComment && correctSide){
            ResetLastError();
            bool deleted=trade.OrderDelete(cancelTicket);
            uint cancelRc=trade.ResultRetcode();
            if(deleted && cancelRc==TRADE_RETCODE_DONE){
               cancelResult="CANCELLED";
               cancelDetail="Exact pending LIMIT deleted ticket="+(string)cancelTicket;
               Print("RAYYAN4 SMART CANCEL OK id=",targetId," ticket=",cancelTicket);
            }else{
               cancelDetail="OrderDelete failed retcode="+IntegerToString((int)cancelRc)+
                  " "+trade.ResultRetcodeDescription()+" lastError="+IntegerToString(GetLastError());
            }
         }else{
            cancelDetail="Order identity rejected comment="+orderComment+
               " type="+IntegerToString((int)orderType);
         }
      }
      pendingAckId=id; pendingAckResult=cancelResult; pendingAckDetail=cancelDetail;
      if(sendAck(pendingAckId,pendingAckResult,pendingAckDetail)){
         lastId=pendingAckId;
         pendingAckId=""; pendingAckResult=""; pendingAckDetail="";
      }
      Print("RAYYAN4 id=",id," type=CANCEL target=",targetId,
            " result=",cancelResult," detail=",cancelDetail);
      return;
   }

   if(side=="TEST") { Print("RAYYAN4 REJECT legacy TEST command; use BUY/SELL market or LIMIT side"); return; }
   double vol=StringToDouble(field(cmd,"volume"));
   double entry=StringToDouble(field(cmd,"entry"));
   double sl=StringToDouble(field(cmd,"sl"));
   double tp=StringToDouble(field(cmd,"tp"));
   double tp1=StringToDouble(field(cmd,"tp1"));
   double maxSpread=StringToDouble(field(cmd,"maxSpread"));
   long refTickMs=(long)StringToInteger(field(cmd,"refTickMs"));
   long localNowMs=(long)TimeLocal()*1000;
   long quoteAgeMs=localNowMs-refTickMs;

   bool ok=false;
   string resultText="REJECT";
   string detail="";
   string requestedSym=field(cmd,"symbol");
   string sym=(requestedSym=="" ? AllowedSymbol : requestedSym);
   bool supported=(sym=="XAUUSDm" || sym=="BTCUSDm" || sym=="ETHUSDm");
   Print("RAYYAN4 COMMAND RECEIVED id=",id," type=",type," side=",side,
         " symbol=",sym," supported=",supported,
         " volume=",DoubleToString(vol,2),
         " entry=",DoubleToString(entry,8)," sl=",DoubleToString(sl,8),
         " tp=",DoubleToString(tp,8)," tp1=",DoubleToString(tp1,8),
         " server=",AccountInfoString(ACCOUNT_SERVER),
         " login=",AccountInfoInteger(ACCOUNT_LOGIN));
   if(supported) SymbolSelect(sym,true);

   MqlTick tick;
   bool haveTick=supported && SymbolInfoTick(sym,tick);
   int digits=(int)SymbolInfoInteger(sym,SYMBOL_DIGITS);
   double point=SymbolInfoDouble(sym,SYMBOL_POINT);
   double minVol=SymbolInfoDouble(sym,SYMBOL_VOLUME_MIN);
   double maxVol=SymbolInfoDouble(sym,SYMBOL_VOLUME_MAX);
   double stepVol=SymbolInfoDouble(sym,SYMBOL_VOLUME_STEP);
   long stopsLevel=SymbolInfoInteger(sym,SYMBOL_TRADE_STOPS_LEVEL);

   // APK chart is sourced from Biquote while orders are validated against the
   // broker quote in MT5. Map the signal levels to the MT5 quote reference
   // captured when the command was queued, preserving the signal's risk distances.
   double refBid=StringToDouble(field(cmd,"refBid"));
   double refAsk=StringToDouble(field(cmd,"refAsk"));
   if(haveTick && refBid>0 && refAsk>=refBid){
      double shift=0.0;
      if(side=="BUY_LIMIT" || side=="BUY") shift=tick.ask-refAsk;
      else if(side=="SELL_LIMIT" || side=="SELL") shift=tick.bid-refBid;
      if(side=="BUY_LIMIT" || side=="SELL_LIMIT" || side=="BUY" || side=="SELL"){
         entry+=shift; sl+=shift; tp+=shift;
         if(tp1>0.0) tp1+=shift;
         if(side=="BUY") entry=tick.ask;
         else if(side=="SELL") entry=tick.bid;
         Print("RAYYAN4 PRICE MAP side=",side,
               " refBid=",DoubleToString(refBid, digits),
               " refAsk=",DoubleToString(refAsk, digits),
               " brokerBid=",DoubleToString(tick.bid, digits),
               " brokerAsk=",DoubleToString(tick.ask, digits),
               " shift=",DoubleToString(shift, digits));
      }
   }

   if(stepVol>0) vol=MathFloor(vol/stepVol+1e-8)*stepVol;
   vol=NormalizeDouble(vol,2);
   entry=NormalizeDouble(entry,digits);
   sl=NormalizeDouble(sl,digits);
   tp=NormalizeDouble(tp,digits);
   if(tp1>0.0) tp1=NormalizeDouble(tp1,digits);

   if(DemoOnly && AccountInfoInteger(ACCOUNT_TRADE_MODE)!=ACCOUNT_TRADE_MODE_DEMO){
      resultText="NOT_DEMO";
   }else if(!supported){
      resultText="UNSUPPORTED_SYMBOL"; detail=sym;
   }else if(!haveTick){
      resultText="NO_TICK";
   }else if(tick.bid<=0.0 || tick.ask<tick.bid){
      resultText="BAD_TICK";
      detail=StringFormat("bid=%.8f ask=%.8f",tick.bid,tick.ask);
   }else if(type=="MARKET" && (refTickMs<=0 || quoteAgeMs < -5000 || quoteAgeMs > 15000)){
      resultText="QUOTE_EXPIRED";
      detail=StringFormat("refTickMs=%I64d localNowMs=%I64d ageMs=%I64d; market quote age must be within -5s..15s",
                          refTickMs,localNowMs,quoteAgeMs);
   }else if(type=="MARKET" && (maxSpread<=0.0 || tick.ask-tick.bid>maxSpread)){
      resultText="SPREAD_FILTER";
      detail=StringFormat("spread=%.8f maximum=%.8f bid=%.8f ask=%.8f",
                          tick.ask-tick.bid,maxSpread,tick.bid,tick.ask);
   }else if(vol<minVol || vol>maxVol){
      resultText="BAD_VOLUME";
      detail=StringFormat("vol=%.2f min=%.2f max=%.2f",vol,minVol,maxVol);
   }else if(entry<=0 || sl<=0 || tp<=0){
      resultText="BAD_VALUES";
   }else if(side=="BUY_LIMIT" && !(entry<tick.ask)){
      resultText="BAD_ENTRY";
      detail=StringFormat("BUY_LIMIT entry=%.5f ask=%.5f",entry,tick.ask);
   }else if(side=="SELL_LIMIT" && !(entry>tick.bid)){
      resultText="BAD_ENTRY";
      detail=StringFormat("SELL_LIMIT entry=%.5f bid=%.5f",entry,tick.bid);
   }else if((side=="BUY_LIMIT" || side=="BUY") && !(sl<entry && tp>entry)){
      resultText="BAD_STOPS";
      detail="BUY requires SL<Entry<TP";
   }else if((side=="SELL_LIMIT" || side=="SELL") && !(tp<entry && sl>entry)){
      resultText="BAD_STOPS";
      detail="SELL requires TP<Entry<SL";
   }else if(type=="MARKET" && tp1>0.0
            && ((side=="BUY" && tp1<=entry) || (side=="SELL" && tp1>=entry))){
      resultText="BAD_TP1";
      detail=StringFormat("market TP1 invalid side=%s entry=%.8f tp1=%.8f",side,entry,tp1);
   }else if(point<=0){
      resultText="BAD_SYMBOL";
   }else if(stopsLevel>0 && MathAbs(entry-sl)/point<stopsLevel){
      resultText="STOP_DISTANCE";
      detail=StringFormat("entry-sl=%.0f min=%d points",MathAbs(entry-sl)/point,stopsLevel);
   }else if(type=="MARKET" && stopsLevel>0 && MathAbs(tp-entry)/point<stopsLevel){
      resultText="TP_DISTANCE";
      detail=StringFormat("tp-entry=%.0f min=%d points",MathAbs(tp-entry)/point,stopsLevel);
   }else{
      bool terminalConnected=(bool)TerminalInfoInteger(TERMINAL_CONNECTED);
      bool terminalTradeAllowed=(bool)TerminalInfoInteger(TERMINAL_TRADE_ALLOWED);
      bool eaTradeAllowed=(bool)MQLInfoInteger(MQL_TRADE_ALLOWED);
      bool accountTradeAllowed=(bool)AccountInfoInteger(ACCOUNT_TRADE_ALLOWED);
      bool accountExpertAllowed=(bool)AccountInfoInteger(ACCOUNT_TRADE_EXPERT);
      string brokerServer=AccountInfoString(ACCOUNT_SERVER);
      long accountLogin=AccountInfoInteger(ACCOUNT_LOGIN);
      Print("RAYYAN4 BROKER CHECK connected=",terminalConnected,
            " terminalTrade=",terminalTradeAllowed," eaTrade=",eaTradeAllowed,
            " accountTrade=",accountTradeAllowed," accountExpert=",accountExpertAllowed,
            " server=",brokerServer," login=",accountLogin);

      if(!terminalConnected){
         resultText="NO_BROKER_CONNECTION";
         detail="TERMINAL_CONNECTED=false server="+brokerServer+" login="+IntegerToString((int)accountLogin);
      }else if(!terminalTradeAllowed || !eaTradeAllowed || !accountTradeAllowed || !accountExpertAllowed){
         resultText="TRADE_NOT_ALLOWED";
         detail=StringFormat("terminal=%d ea=%d account=%d expert=%d server=%s",
            (int)terminalTradeAllowed,(int)eaTradeAllowed,(int)accountTradeAllowed,
            (int)accountExpertAllowed,brokerServer);
      }else{
         // Snapshot the connection immediately before the request. This is a point-in-time
         // indicator only; the trade server can disconnect between this check and OrderSend.
         Print("RAYYAN4 SEND PRECHECK time=",TimeToString(TimeCurrent(),TIME_DATE|TIME_SECONDS),
               " connected=",(bool)TerminalInfoInteger(TERMINAL_CONNECTED),
               " terminalTrade=",(bool)TerminalInfoInteger(TERMINAL_TRADE_ALLOWED),
               " eaTrade=",(bool)MQLInfoInteger(MQL_TRADE_ALLOWED),
               " accountTrade=",(bool)AccountInfoInteger(ACCOUNT_TRADE_ALLOWED),
               " accountExpert=",(bool)AccountInfoInteger(ACCOUNT_TRADE_EXPERT),
               " server=",brokerServer," login=",accountLogin,
               " symbol=",sym," side=",side);

         trade.SetAsyncMode(false);
         trade.SetExpertMagicNumber(RAYYAN_MAGIC);
         trade.SetTypeFillingBySymbol(sym);
         ResetLastError();
         if(side=="BUY_LIMIT") ok=trade.BuyLimit(vol,entry,sym,sl,tp,ORDER_TIME_GTC,0,"R4-"+id);
         else if(side=="SELL_LIMIT") ok=trade.SellLimit(vol,entry,sym,sl,tp,ORDER_TIME_GTC,0,"R4-"+id);
         else if(side=="BUY") ok=trade.Buy(vol,sym,0.0,sl,tp,"R4-"+id);
         else if(side=="SELL") ok=trade.Sell(vol,sym,0.0,sl,tp,"R4-"+id);
         else { resultText="BAD_SIDE"; detail=side; }

         uint rc=trade.ResultRetcode();
         int sendLastError=GetLastError();
         bool connectedAfter=(bool)TerminalInfoInteger(TERMINAL_CONNECTED);
         bool brokerAccepted=(rc==TRADE_RETCODE_PLACED || rc==TRADE_RETCODE_DONE);
         string rcDescription=trade.ResultRetcodeDescription();
         if(side=="BUY_LIMIT" || side=="SELL_LIMIT" || side=="BUY" || side=="SELL"){
            if(ok && brokerAccepted){
               resultText="EXECUTED";
            }else if(rc==TRADE_RETCODE_CONNECTION){
               resultText="NO_BROKER_CONNECTION";
               detail="MT5 returned TRADE_RETCODE_CONNECTION(10031); terminalConnectedBefore="+
                      IntegerToString((int)terminalConnected)+" connectedAfter="+
                      IntegerToString((int)connectedAfter)+" server="+brokerServer+
                      " login="+IntegerToString((int)accountLogin)+
                      ". No automatic resubmission; verify MT5 Trade/Journal before retry. retcode=10031";
            }else{
               resultText="FAILED";
               detail=rcDescription+" retcode="+IntegerToString((int)rc)+
                      " lastError="+IntegerToString(sendLastError)+
                      " order="+(string)trade.ResultOrder();
            }
         }
         Print("RAYYAN4 TRADE CHECK time=",TimeToString(TimeCurrent(),TIME_DATE|TIME_SECONDS),
               " symbol=",sym," side=",side," vol=",DoubleToString(vol,2),
               " entry=",DoubleToString(entry,digits)," bid=",DoubleToString(tick.bid,digits),
               " ask=",DoubleToString(tick.ask,digits)," sl=",DoubleToString(sl,digits),
               " tp=",DoubleToString(tp,digits)," retcode=",rc," desc=",rcDescription,
               " ok=",ok," lastError=",sendLastError," order=",trade.ResultOrder(),
               " connectedBefore=",terminalConnected," connectedAfter=",connectedAfter,
               " server=",brokerServer);
      }
   }

   if(resultText=="EXECUTED"){
      trackedOrderId=id;
      if(tp1>0.0 && (((side=="BUY_LIMIT" || side=="BUY") && entry<tp1 && tp1<tp)
                    ||((side=="SELL_LIMIT" || side=="SELL") && tp<tp1 && tp1<entry))){
         GlobalVariableSet("R8_TP1_"+id,tp1);
         Print("RAYYAN4 TP1 protection target saved id=",id," tp1=",DoubleToString(tp1,digits));
      }
   }
   Print("RAYYAN4 id=",id," side=",side," result=",resultText,
         " detail=",detail," retcode=",trade.ResultRetcode());
   pendingAckId=id; pendingAckResult=resultText; pendingAckDetail=detail;
   if(sendAck(pendingAckId,pendingAckResult,pendingAckDetail)){
      lastId=pendingAckId;
      pendingAckId=""; pendingAckResult=""; pendingAckDetail="";
   }
}



// Native M15 candle countdown displayed in the captured chart and updated each timer pass.
void updateChartCountdown(){
   datetime bar=iTime(_Symbol,PERIOD_M15,0);
   int periodSeconds=PeriodSeconds(PERIOD_M15);
   if(bar<=0 || periodSeconds<=0) return;
   // TimeTradeServer is terminal-estimated between ticks; the display timer does not gate entries.
   datetime serverNow=TimeTradeServer();
   if(serverNow<=0)serverNow=TimeCurrent();
   int remain=(int)MathMax(0,periodSeconds-(serverNow-bar));
   string label=StringFormat("%02d:%02d",remain/60,remain%60);
   const string name="RAYYAN_MT5_BAR_TIMER";
   if(ObjectFind(0,name)<0 && !ObjectCreate(0,name,OBJ_LABEL,0,0,0)){
      Print("RAYYAN TIMER CREATE FAILED err=",GetLastError()); return;
   }
   // Re-apply every property on every refresh so an existing chart object
   // also moves to the requested corner after an EA update/reinitialization.
   ObjectSetInteger(0,name,OBJPROP_CORNER,CORNER_RIGHT_LOWER);
   ObjectSetInteger(0,name,OBJPROP_ANCHOR,ANCHOR_RIGHT_LOWER);
   ObjectSetInteger(0,name,OBJPROP_XDISTANCE,18);
   ObjectSetInteger(0,name,OBJPROP_YDISTANCE,18);
   ObjectSetInteger(0,name,OBJPROP_COLOR,clrWhite);
   ObjectSetInteger(0,name,OBJPROP_FONTSIZE,10);
   ObjectSetInteger(0,name,OBJPROP_ZORDER,10060);
   ObjectSetInteger(0,name,OBJPROP_BACK,false);
   ObjectSetString(0,name,OBJPROP_FONT,"Arial");
   ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
   ObjectSetString(0,name,OBJPROP_TEXT,label);
}

void uploadChartSnapshot(){
   // Full chart screenshots are expensive under Winlator; trade polling stays at 1s,
   // while the visual mirror refreshes at a lighter cadence.
   if(GetTickCount()-lastScreenshotTick<2500) return;
   lastScreenshotTick=GetTickCount();
   string filename="rayyan_mt5_chart.png";
   ResetLastError();
   if(!ChartScreenShot(0,filename,1000,500,ALIGN_RIGHT)){
      Print("RAYYAN CHART SCREENSHOT FAILED err=",GetLastError()); return;
   }
   Sleep(100);
   int fh=FileOpen(filename,FILE_READ|FILE_BIN|FILE_SHARE_READ);
   if(fh==INVALID_HANDLE){Print("RAYYAN CHART FILE OPEN FAILED err=",GetLastError());return;}
   ulong size=FileSize(fh);
   if(size<8||size>2000000){FileClose(fh);Print("RAYYAN CHART IMAGE SIZE INVALID=",size);return;}
   char data[]; ArrayResize(data,(int)size);
   uint read=FileReadArray(fh,data,0,(uint)size);
   FileClose(fh);
   if(read!=size){Print("RAYYAN CHART READ MISMATCH ",read,"/",size);return;}
   char result[]; string responseHeaders="";
   string headers="Content-Type: image/png\r\n";
   ResetLastError();
   int code=WebRequest("POST",GatewayUrl+"/chart/upload",headers,2500,data,result,responseHeaders);
   if(code!=200){
      if(TimeCurrent()-lastDiag>=10){
         lastDiag=TimeCurrent();
         Print("RAYYAN CHART PUBLISH FAILED HTTP=",code," err=",GetLastError());
      }
   }else{
      Print("RAYYAN MT5 CHART PUBLISHED symbol=",_Symbol," tf=",EnumToString(_Period),
            " bid=",DoubleToString(SymbolInfoDouble(_Symbol,SYMBOL_BID),_Digits),
            " ask=",DoubleToString(SymbolInfoDouble(_Symbol,SYMBOL_ASK),_Digits));
   }
}

// TP2-approach retrace protection for positions sent by this EA only.
void manageTP2RetraceProtection(){
   if(!EnableTP2RetraceProtection) return;
   if(DemoOnly && AccountInfoInteger(ACCOUNT_TRADE_MODE)!=ACCOUNT_TRADE_MODE_DEMO) return;
   if(!TerminalInfoInteger(TERMINAL_CONNECTED)
      || !TerminalInfoInteger(TERMINAL_TRADE_ALLOWED)
      || !MQLInfoInteger(MQL_TRADE_ALLOWED)
      || !AccountInfoInteger(ACCOUNT_TRADE_ALLOWED)
      || !AccountInfoInteger(ACCOUNT_TRADE_EXPERT)) return;

   double fallbackR=MathMax(0.5,MathMin(5.0,TP1FallbackRiskMultiple));
   for(int i=PositionsTotal()-1;i>=0;i--){
      ulong ticket=PositionGetTicket(i);
      if(ticket==0 || !PositionSelectByTicket(ticket)) continue;
      if(PositionGetInteger(POSITION_MAGIC)!=RAYYAN_MAGIC) continue;

      string symbol=PositionGetString(POSITION_SYMBOL);
      string comment=PositionGetString(POSITION_COMMENT);
      string orderId=(StringFind(comment,"R4-")==0 ? StringSubstr(comment,3) : trackedOrderId);
      long positionId=PositionGetInteger(POSITION_IDENTIFIER);
      string armedKey="R8_TP2A_"+(string)positionId;
      string tp1Key=(orderId!="" ? "R8_TP1_"+orderId : "");
      ENUM_POSITION_TYPE posType=(ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
      double entry=PositionGetDouble(POSITION_PRICE_OPEN);
      double sl=PositionGetDouble(POSITION_SL);
      double tp2=PositionGetDouble(POSITION_TP);
      double risk=MathAbs(entry-sl);
      if(entry<=0.0 || sl<=0.0 || tp2<=0.0 || risk<=0.0) continue;

      double tp1=0.0;
      if(tp1Key!="" && GlobalVariableCheck(tp1Key))
         tp1=GlobalVariableGet(tp1Key);
      bool tp1Valid=(posType==POSITION_TYPE_BUY
         ? (sl<entry && entry<tp1 && tp1<tp2)
         : (tp2<tp1 && tp1<entry && entry<sl));
      // Recompute TP1 when actual fill/slippage makes the submitted level inconsistent.
      if(!tp1Valid){
         tp1=(posType==POSITION_TYPE_BUY ? entry+risk*fallbackR : entry-risk*fallbackR);
         tp1=NormalizeDouble(tp1,(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS));
      }
      if(posType==POSITION_TYPE_BUY && !(sl<entry && entry<tp1 && tp1<tp2)) continue;
      if(posType==POSITION_TYPE_SELL && !(tp2<tp1 && tp1<entry && entry<sl)) continue;

      MqlTick tick;
      if(!SymbolInfoTick(symbol,tick) || tick.bid<=0.0 || tick.ask<tick.bid) continue;
      // Arm as soon as the executable side of the quote reaches TP1.
      // After that, a closed M1 candle must confirm a reversal before TP2.
      bool armed=GlobalVariableCheck(armedKey) && GlobalVariableGet(armedKey)>0.0;
      bool reachedTP1=(posType==POSITION_TYPE_BUY ? tick.bid>=tp1 : tick.ask<=tp1);
      if(!armed && reachedTP1){
         GlobalVariableSet(armedKey,(double)TimeCurrent());
         armed=true;
         Print("RAYYAN4 TP1 PROFIT PROTECTION ARMED symbol=",symbol," side=",
               (posType==POSITION_TYPE_BUY?"BUY":"SELL"),
               " entry=",DoubleToString(entry,(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS)),
               " tp1=",DoubleToString(tp1,(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS)),
               " tp2=",DoubleToString(tp2,(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS)));
      }
      if(!armed) continue;

      datetime closedBarTime=iTime(symbol,PERIOD_M1,1);
      if(closedBarTime<=0) continue;
      // Ignore candles that closed before TP1 was reached; only react to a new reversal.
      double armedAt=GlobalVariableCheck(armedKey)?GlobalVariableGet(armedKey):0.0;
      if(armedAt<=0.0 || (double)closedBarTime<=armedAt) continue;
      string candleKey="R8_TP2C_"+(string)positionId;
      double lastCheckedBar=GlobalVariableCheck(candleKey)?GlobalVariableGet(candleKey):0.0;
      if((double)closedBarTime<=lastCheckedBar) continue;
      double cOpen=iOpen(symbol,PERIOD_M1,1);
      double cClose=iClose(symbol,PERIOD_M1,1);
      double prevLow=iLow(symbol,PERIOD_M1,2);
      double prevHigh=iHigh(symbol,PERIOD_M1,2);
      if(cOpen<=0.0 || cClose<=0.0 || prevLow<=0.0 || prevHigh<=0.0) continue;

      // BUY: bearish close breaks prior M1 low; SELL: bullish close breaks prior M1 high.
      bool reversal=(posType==POSITION_TYPE_BUY
         ? (cClose<cOpen && cClose<prevLow)
         : (cClose>cOpen && cClose>prevHigh));
      GlobalVariableSet(candleKey,(double)closedBarTime);
      if(!reversal) continue;

      trade.SetAsyncMode(false);
      trade.SetExpertMagicNumber(RAYYAN_MAGIC);
      trade.SetTypeFillingBySymbol(symbol);
      ResetLastError();
      bool closed=trade.PositionClose(ticket);
      uint rc=trade.ResultRetcode();
      int lastError=GetLastError();
      if(closed && (rc==TRADE_RETCODE_DONE || rc==TRADE_RETCODE_DONE_PARTIAL)){
         Print("RAYYAN4 TP2 RETRACE EXIT symbol=",symbol," side=",
               (posType==POSITION_TYPE_BUY?"BUY":"SELL"),
               " reason=TP1 reached then confirmed M1 reversal before TP2 ticket=",ticket,
               " tp1=",DoubleToString(tp1,(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS)),
               " bid=",DoubleToString(tick.bid,(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS)),
               " ask=",DoubleToString(tick.ask,(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS)),
               " retcode=",rc);
         if(!PositionSelectByTicket(ticket)){
            GlobalVariableDel(armedKey);
            string candleKeyCleanup="R8_TP2C_"+(string)positionId;
            if(GlobalVariableCheck(candleKeyCleanup)) GlobalVariableDel(candleKeyCleanup);
            if(tp1Key!="" && GlobalVariableCheck(tp1Key)) GlobalVariableDel(tp1Key);
         }
      }else{
         string failKey="R8_TP2F_"+(string)positionId;
         double lastLog=GlobalVariableCheck(failKey)?GlobalVariableGet(failKey):0.0;
         if((double)TimeCurrent()-lastLog>=10.0){
            GlobalVariableSet(failKey,(double)TimeCurrent());
            Print("RAYYAN4 TP2 RETRACE EXIT FAILED symbol=",symbol," ticket=",ticket,
                  " retcode=",rc," desc=",trade.ResultRetcodeDescription()," lastError=",lastError,
                  " • broker SL/TP remain active");
         }
      }
   }
}


// Publish a read-only snapshot of Rayyan-managed order lifecycle. This is
// separate from /next and /ack; it never changes trade state.
void publishOrderState(){
   string managedId=trackedOrderId;
   string state="NONE", ticketText="", symbol="", side="", priceText="0";

   // Positions dominate pending state: if a LIMIT has filled, AUTO ENTRY must
   // stay locked until that position is gone. This is deliberately conservative.
   for(int i=PositionsTotal()-1;i>=0;i--){
      ulong ticket=PositionGetTicket(i);
      if(ticket==0) continue;
      string comment=PositionGetString(POSITION_COMMENT);
      long positionMagic=PositionGetInteger(POSITION_MAGIC);
      bool tagged=StringFind(comment,"R4-")==0;
      if(!tagged && positionMagic!=RAYYAN_MAGIC) continue;
      string oid=tagged ? StringSubstr(comment,3)
                        : (managedId!="" ? managedId : "UNKNOWN_POSITION");
      if(managedId!="" && oid!=managedId) continue;
      managedId=oid; trackedOrderId=oid;
      state="POSITION"; ticketText=(string)ticket;
      symbol=PositionGetString(POSITION_SYMBOL);
      ENUM_POSITION_TYPE pt=(ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
      side=(pt==POSITION_TYPE_BUY ? "BUY" : "SELL");
      priceText=DoubleToString(PositionGetDouble(POSITION_PRICE_OPEN),
                               (int)SymbolInfoInteger(symbol,SYMBOL_DIGITS));
      break;
   }

   if(state!="POSITION"){
      for(int i=OrdersTotal()-1;i>=0;i--){
         ulong ticket=OrderGetTicket(i);
         if(ticket==0) continue;
         string comment=OrderGetString(ORDER_COMMENT);
         long orderMagic=OrderGetInteger(ORDER_MAGIC);
         bool tagged=StringFind(comment,"R4-")==0;
         if(!tagged && orderMagic!=RAYYAN_MAGIC) continue;
         string oid=tagged ? StringSubstr(comment,3)
                           : (managedId!="" ? managedId : "UNKNOWN_PENDING");
         if(managedId!="" && oid!=managedId) continue;
         ENUM_ORDER_TYPE ot=(ENUM_ORDER_TYPE)OrderGetInteger(ORDER_TYPE);
         if(ot!=ORDER_TYPE_BUY_LIMIT && ot!=ORDER_TYPE_SELL_LIMIT) continue;
         managedId=oid; trackedOrderId=oid;
         state="PENDING"; ticketText=(string)ticket;
         symbol=OrderGetString(ORDER_SYMBOL);
         side=(ot==ORDER_TYPE_BUY_LIMIT ? "BUY_LIMIT" : "SELL_LIMIT");
         priceText=DoubleToString(OrderGetDouble(ORDER_PRICE_OPEN),
                                  (int)SymbolInfoInteger(symbol,SYMBOL_DIGITS));
         break;
      }
   }

   if(managedId=="") managedId="NONE";
   string path="/state?id="+urlEncode(managedId)+
      "&state="+urlEncode(state)+
      "&ticket="+urlEncode(ticketText)+
      "&symbol="+urlEncode(symbol)+
      "&side="+urlEncode(side)+
      "&price="+urlEncode(priceText);
   int code=-1;
   string body="",diagnostic="";
   if(!gatewayGet(path,code,body,diagnostic) || code!=200){
      if(TimeCurrent()-lastDiag>=10){
         lastDiag=TimeCurrent();
         Print("RAYYAN4 STATE HTTP ERROR code=",code,
               " err=",GetLastError()," detail=",diagnostic);
      }
   }
}

void quoteDiagnostic(int index,string symbol,string state,string detail){
   uint nowMs=GetTickCount();
   if(state!=quoteDiagState[index] || (uint)(nowMs-quoteDiagAtMs[index])>=30000){
      quoteDiagAtMs[index]=nowMs;
      quoteDiagState[index]=state;
      Print("RAYYAN4 QUOTE DIAG symbol=",symbol," state=",state," ",detail);
   }
}

// /next heartbeat is separate from quote freshness. Log silent symbol/tick failures.
void publishMarketQuotes(){
   // Timer runs every 100ms; this guard avoids excessive synchronous WebRequests.
   uint nowMs=GetTickCount();
   if(lastQuotePublishAttemptMs!=0 && (uint)(nowMs-lastQuotePublishAttemptMs)<100) return;

   string symbols[3]={"XAUUSDm","BTCUSDm","ETHUSDm"};
   bool included[3];
   string details[3];
   long candidateTickMs[3];
   double candidateBid[3],candidateAsk[3];
   for(int i=0;i<3;i++){
      included[i]=false; details[i]="";
      candidateTickMs[i]=0; candidateBid[i]=0; candidateAsk[i]=0;
   }
   string batch="";
   int count=0;
   for(int i=0;i<ArraySize(symbols);i++){
      string sym=symbols[i];
      if(!SymbolSelect(sym,true)){
         quoteDiagnostic(i,sym,"SYMBOL_SELECT_FAILED","check exact broker symbol name and Market Watch");
         continue;
      }
      MqlTick tick;
      if(!SymbolInfoTick(sym,tick)){
         quoteDiagnostic(i,sym,"NO_TICK","SymbolInfoTick returned false; check symbol subscription and market session");
         continue;
      }
      if(tick.bid<=0||tick.ask<tick.bid||tick.time_msc<=0){
         quoteDiagnostic(i,sym,"INVALID_TICK",
            "bid="+DoubleToString(tick.bid,8)+" ask="+DoubleToString(tick.ask,8)+
            " tickms="+(string)tick.time_msc);
         continue;
      }
      int digits=(int)SymbolInfoInteger(sym,SYMBOL_DIGITS);
      double point=SymbolInfoDouble(sym,SYMBOL_POINT);
      if(point<=0){
         quoteDiagnostic(i,sym,"INVALID_POINT","SYMBOL_POINT="+DoubleToString(point,10));
         continue;
      }
      // Avoid uploading unchanged snapshots; preserve broker precision and tick time.
      if(tick.time_msc==quoteLastPublishedTickMs[i]
         && tick.bid==quoteLastPublishedBid[i] && tick.ask==quoteLastPublishedAsk[i])
         continue;
      if(StringLen(batch)>0)batch+="\n";
      batch+="symbol="+sym+
         ";bid="+DoubleToString(tick.bid,digits)+
         ";ask="+DoubleToString(tick.ask,digits)+
         ";point="+DoubleToString(point,10)+
         ";digits="+IntegerToString(digits)+
         ";tickms="+(string)tick.time_msc;
      included[i]=true;
      candidateTickMs[i]=tick.time_msc;
      candidateBid[i]=tick.bid;
      candidateAsk[i]=tick.ask;
      details[i]="bid="+DoubleToString(tick.bid,digits)+" ask="+DoubleToString(tick.ask,digits)+
         " digits="+IntegerToString(digits)+" point="+DoubleToString(point,10)+
         " tickms="+(string)tick.time_msc;
      count++;
   }
   if(count==0||StringLen(batch)==0)return;

   string base=GatewayUrl;
   while(StringLen(base)>0 && StringSubstr(base,StringLen(base)-1,1)=="/")
      base=StringSubstr(base,0,StringLen(base)-1);
   if(StringFind(base,"http://")!=0 && StringFind(base,"https://")!=0)return;

   char requestData[],responseData[];
   string responseHeaders="";
   int bytes=StringToCharArray(batch,requestData,0,WHOLE_ARRAY,CP_UTF8);
   if(bytes<=1)return;
   ArrayResize(requestData,bytes-1);
   lastQuotePublishAttemptMs=GetTickCount();
   ResetLastError();
   int code=WebRequest("POST",base+"/quote/upload",
      "Content-Type: text/plain; charset=utf-8\r\n",350,
      requestData,responseData,responseHeaders);
   string response=CharArrayToString(responseData,0,WHOLE_ARRAY,CP_UTF8);
   if(code!=200||StringFind(response,"QUOTE OK")!=0){
      for(int i=0;i<3;i++)if(included[i])
         quoteDiagnostic(i,symbols[i],"PUBLISH_FAILED",
            "tick batch http="+IntegerToString(code)+" err="+IntegerToString(GetLastError())+
            " response="+response);
   }else{
      for(int i=0;i<3;i++)if(included[i]){
         quoteLastPublishedTickMs[i]=candidateTickMs[i];
         quoteLastPublishedBid[i]=candidateBid[i];
         quoteLastPublishedAsk[i]=candidateAsk[i];
         quoteDiagnostic(i,symbols[i],"QUOTE_PUBLISHED",details[i]);
      }
   }
}

// Publish actual MT5 CopyRates OHLC to the APK-native chart; screenshots are not used as chart data.
// Publish OHLC for every APK market in one Gateway request. Chart selection in the APK
// must not depend on which symbol/timeframe happens to be open in the MT5 desktop.
void publishNativeChartBars(){
   uint now=GetTickCount();
   if(now-lastNativeBarsTick<1000) return;
   lastNativeBarsTick=now;
   string symbols[3]={"XAUUSDm","BTCUSDm","ETHUSDm"};
   ENUM_TIMEFRAMES frames[6]={PERIOD_M1,PERIOD_M5,PERIOD_M15,PERIOD_H1,PERIOD_H4,PERIOD_D1};
   string names[6]={"M1","M5","M15","H1","H4","D1"};
   string batch="";
   int series=0;
   for(int i=0;i<ArraySize(symbols);i++){
      string sym=symbols[i];
      if(!SymbolSelect(sym,true)){
         quoteDiagnostic(i,sym,"BARS_SYMBOL_SELECT_FAILED","cannot publish native OHLC; check exact broker symbol");
         continue;
      }
      for(int j=0;j<ArraySize(frames);j++){
         int count=50;
         if(appendBarsForTimeframe(sym,frames[j],names[j],count,batch))series++;
      }
   }
   if(series==0 || StringLen(batch)==0){
      if(TimeCurrent()-lastDiag>=30){
         lastDiag=TimeCurrent();
         Print("RAYYAN NATIVE BARS WAIT: CopyRates has not supplied enough history; check Market Watch symbols/history");
      }
      return;
   }
   string base=GatewayUrl;
   while(StringLen(base)>0 && StringSubstr(base,StringLen(base)-1,1)=="/")
      base=StringSubstr(base,0,StringLen(base)-1);
   if(StringFind(base,"http://")!=0 && StringFind(base,"https://")!=0) return;
   char requestData[],responseData[];
   string responseHeaders="";
   int bytes=StringToCharArray(batch,requestData,0,WHOLE_ARRAY,CP_UTF8);
   if(bytes<=1) return;
   ArrayResize(requestData,bytes-1);
   ResetLastError();
   int code=WebRequest("POST",base+"/bars/upload",
      "Content-Type: text/plain; charset=utf-8\r\n",5000,
      requestData,responseData,responseHeaders);
   string response=CharArrayToString(responseData,0,WHOLE_ARRAY,CP_UTF8);
   if(code!=200 || StringFind(response,"BARS OK")!=0){
      if(TimeCurrent()-lastDiag>=10){
         lastDiag=TimeCurrent();
         Print("RAYYAN NATIVE BARS FAILED http=",code," err=",GetLastError(),
               " series=",series," body=",response);
      }
   }else if(TimeCurrent()-lastDiag>=30){
      lastDiag=TimeCurrent();
      Print("RAYYAN NATIVE BARS OK series=",series," body=",response);
   }
}
bool appendBarsForTimeframe(string symbol,ENUM_TIMEFRAMES tf,string tfName,int count,string &batch){
   MqlRates rates[];
   ArraySetAsSeries(rates,true);
   int copied=CopyRates(symbol,tf,0,count,rates);
   if(copied<2) return false;
   int digits=(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS);
   string bars="";
   for(int i=copied-1;i>=0;i--){
      if(StringLen(bars)>0) bars+="|";
      bars+=IntegerToString((long)rates[i].time*1000)+","+
         DoubleToString(rates[i].open,digits)+","+
         DoubleToString(rates[i].high,digits)+","+
         DoubleToString(rates[i].low,digits)+","+
         DoubleToString(rates[i].close,digits);
   }
   if(StringLen(batch)>0) batch+="\n";
   batch+="symbol="+symbol+";tf="+tfName+";bars="+bars+";serverTime="+IntegerToString((long)TimeCurrent()*1000);
   return true;
}

// Local LAN bridge uses WebRequest (not MQL5 TCP sockets).
// Add the exact GatewayUrl base to MT5 Tools > Options > Expert Advisors > Allow WebRequest.
bool gatewayGet(string path,int &httpCode,string &body,string &diagnostic){
   httpCode=-1; body=""; diagnostic="";
   string base=GatewayUrl;
   while(StringLen(base)>0 && StringSubstr(base,StringLen(base)-1,1)=="/")
      base=StringSubstr(base,0,StringLen(base)-1);
   if(StringFind(base,"http://")!=0 && StringFind(base,"https://")!=0){
      diagnostic="GatewayUrl must start with http:// or https://";
      return false;
   }

   // Use WebRequest rather than SocketConnect: MT5 may reject socket calls
   // with error 4014. The base URL must be added to Tools > Options >
   // Expert Advisors > Allow WebRequest for listed URL.
   string url=base+path;
   string responseHeaders="";
   char requestData[];
   char responseData[];
   // Use WebRequest's cookie/referer overload with an explicit zero-length GET body.
   // This is more compatible with MetaTrader builds that reject an empty array in
   // the headers overload with internal error 1001 / runtime error 4006.
   ResetLastError();
   int status=WebRequest("GET",url,"","",2500,requestData,0,responseData,responseHeaders);
   int err=GetLastError();
   if(status==-1 || status==1001){
      diagnostic="WebRequest has no HTTP connection status="+IntegerToString(status)+
                 " err="+IntegerToString(err)+"; allow URL "+base+
                 " in MT5 Expert Advisors options and check Winlator LAN reachability";
      return false;
   }
   httpCode=status;
   body=CharArrayToString(responseData,0,ArraySize(responseData),CP_UTF8);
   return (status>=100 && status<=599);
}

int headerContentLength(string headers){
   string lines[];
   int count=StringSplit(headers,'\n',lines);
   for(int i=0;i<count;i++){
      string line=lines[i];
      StringReplace(line,"\r","");
      if(StringFind(line,"Content-Length:")==0)
         return (int)StringToInteger(StringSubstr(line,StringLen("Content-Length:")));
   }
   return -1;
}

bool sendAck(string id,string resultText,string detail){
   string path="/ack?id="+urlEncode(id)+"&result="+urlEncode(resultText)+"&detail="+urlEncode(detail);
   int code=-1;
   string body="",transportDetail="";
   ResetLastError();
   bool received=gatewayGet(path,code,body,transportDetail);
   if(received && code==200 && (StringFind(body,"ACK OK")>=0 || StringFind(body,"ACK STALE")>=0)) return true;
   if(TimeCurrent()-lastDiag>=10){
      lastDiag=TimeCurrent();
      Print("RAYYAN4 ACK HTTP RETRY id=",id," transport=",received," code=",code,
            " err=",GetLastError()," detail=",transportDetail," response=",body);
   }
   return false;
}

string field(string s,string key){
   string p=key+"=";
   int a=StringFind(s,p);
   if(a<0)return "";
   a+=StringLen(p);
   int b=StringFind(s,";",a);
   if(b<0)b=StringLen(s);
   return StringSubstr(s,a,b-a);
}

string urlEncode(string s){
   string out="";
   for(int i=0;i<StringLen(s);i++){
      ushort c=StringGetCharacter(s,i);
      if((c>='0'&&c<='9')||(c>='A'&&c<='Z')||(c>='a'&&c<='z')||c=='-'||c=='_'||c=='.') out+=ShortToString((short)c);
      else if(c==' ') out+="+";
      else { out+="%"; out+=StringFormat("%02X",c); }
   }
   return out;
}


// The indicator queue is independent: it never reads or clears trade /next.
bool indicatorGet(string path,string &out){
   int code=-1;
   string diagnostic="";
   bool ok=gatewayGet(path,code,out,diagnostic);
   if(!ok || code!=200){
      if(TimeCurrent()-lastIndicatorDiag>=30){
         lastIndicatorDiag=TimeCurrent();
         Print("RAYYAN4 INDICATOR HTTP ERROR code=",code,
               " detail=",diagnostic," path=",path);
      }
      return false;
   }
   return true;
}

void processIndicatorQueue(){
   string cmd="";
   if(indicatorGet("/indicator_next",cmd) && StringLen(cmd)>5){
      string id=field(cmd,"id");
      if(id!="" && id!=lastIndicatorCommandId){
         string targetSymbol=field(cmd,"symbol");
         ENUM_TIMEFRAMES targetPeriod=parsePeriod(field(cmd,"tf"));
         if(targetSymbol!="" && targetPeriod!=PERIOD_CURRENT &&
            (ChartSymbol(0)!=targetSymbol || ChartPeriod(0)!=targetPeriod)){
            ResetLastError();
            if(SymbolSelect(targetSymbol,true) &&
               ChartSetSymbolPeriod(0,targetSymbol,targetPeriod)){
               Print("RAYYAN4 chart sync requested ",targetSymbol," ",field(cmd,"tf"));
               return; // leave command pending until the chart change is active
            }
            Print("RAYYAN4 chart sync failed target=",targetSymbol,
                  " tf=",field(cmd,"tf")," err=",GetLastError());
            return; // never ACK a chart state that was not applied
         }

         string requestedStrategy=field(cmd,"strategy");
         if(requestedStrategy!="STANDAR" && requestedStrategy!="EXCELLENT" &&
            requestedStrategy!="POWERFULL") requestedStrategy="OFF";
         indicatorStrategy=requestedStrategy;
         // Only STANDAR owns the EMA50/EMA200, SR and Fibonacci drawing layer.
         // EXCELLENT uses its own internal EMA20/50 + RSI/ATR calculations;
         // POWERFULL uses its distribution model and must not inherit classic overlays.
         onEma50=(indicatorStrategy=="STANDAR" && field(cmd,"ema50")=="1");
         onEma200=(indicatorStrategy=="STANDAR" && field(cmd,"ema200")=="1");
         onSR=(indicatorStrategy=="STANDAR" && field(cmd,"sr")=="1");
         onFibo=(indicatorStrategy=="STANDAR" && field(cmd,"fibo")=="1");
         applyAll();

         string ack="";
         if(indicatorGet("/indicator_ack?id="+id,ack) &&
            StringFind(ack,"INDICATOR ACK OK")>=0){
            lastIndicatorCommandId=id;
            Print("RAYYAN4 indicators ACK id=",id,
                  " strategy=",indicatorStrategy,
                  " EMA50=",onEma50," EMA200=",onEma200,
                  " SR=",onSR," FIBO=",onFibo);
         }else{
            Print("RAYYAN4 indicator ACK not confirmed id=",id,
                  " response=",ack);
            return;
         }
      }
   }

   datetime bar=iTime(_Symbol,_Period,0);
   if(bar!=0 && bar!=lastIndicatorBar){
      lastIndicatorBar=bar;
      applyAll();
   }
}

ENUM_TIMEFRAMES parsePeriod(string tf){
   if(tf=="M1")return PERIOD_M1;
   if(tf=="M5")return PERIOD_M5;
   if(tf=="M15")return PERIOD_M15;
   if(tf=="H1")return PERIOD_H1;
   if(tf=="H4")return PERIOD_H4;
   if(tf=="D1")return PERIOD_D1;
   return PERIOD_CURRENT;
}

void cleanupDuplicateEmaLayers(){
   long windows=ChartGetInteger(0,CHART_WINDOWS_TOTAL);
   for(int window=(int)windows-1;window>=0;window--){
      int total=ChartIndicatorsTotal(0,window);
      for(int i=total-1;i>=0;i--){
         string shortName=ChartIndicatorName(0,window,i);
         string upper=shortName;
         StringToUpper(upper);
         if(StringFind(upper,"EMA")>=0 || StringFind(upper,"RAYYANCOLOREDEMA")>=0
            || StringFind(upper,"MOVING AVERAGE")>=0){
            if(ChartIndicatorDelete(0,window,shortName))
               Print("RAYYAN4 removed duplicate chart MA indicator: ",shortName);
         }
      }
   }
   int totalObjects=ObjectsTotal(0,0,-1);
   for(int i=totalObjects-1;i>=0;i--){
      string objectName=ObjectName(0,i,0,-1);
      string upperObject=objectName;
      StringToUpper(upperObject);
      if(StringFind(upperObject,"RAYYAN")==0 && StringFind(upperObject,"EMA")>=0)
         ObjectDelete(0,objectName);
   }
}

void applyAll(){
   drawEmaSegments(hEma50,"RAYYAN_EMA50_SEG_",onEma50,clrOrange);
   drawEmaSegments(hEma200,"RAYYAN_EMA200_SEG_",onEma200,clrMediumOrchid);
   updateSR();
   updateFibo();
   ChartRedraw(0);
}

void deleteEmaSegments(string prefix){
   int total=ObjectsTotal(0,0,-1);
   for(int i=total-1;i>=0;i--){
      string name=ObjectName(0,i,0,-1);
      if(StringFind(name,prefix)==0)ObjectDelete(0,name);
   }
}

// EMA curves use chart objects so their colors are controlled by the EA itself;
// a separate EA or custom indicator is not required.
void drawEmaSegments(int handle,string prefix,bool enabled,color lineColor){
   deleteEmaSegments(prefix);
   if(!enabled || handle==INVALID_HANDLE)return;

   int available=Bars(_Symbol,_Period);
   if(available<3)return;
   int count=(int)MathMin(RAYYAN_EMA_DRAW_BARS,available-1);
   double values[];
   datetime times[];
   ArraySetAsSeries(values,true);
   ArraySetAsSeries(times,true);
   int copiedValues=CopyBuffer(handle,0,0,count,values);
   int copiedTimes=CopyTime(_Symbol,_Period,0,count,times);
   int usable=(int)MathMin(copiedValues,copiedTimes);
   if(usable<3)return;

   for(int i=usable-2;i>=0;i--){
      string name=prefix+IntegerToString(i);
      if(!ObjectCreate(0,name,OBJ_TREND,0,
                       times[i+1],values[i+1],times[i],values[i]))
         continue;
      ObjectSetInteger(0,name,OBJPROP_COLOR,lineColor);
      ObjectSetInteger(0,name,OBJPROP_WIDTH,2);
      ObjectSetInteger(0,name,OBJPROP_STYLE,STYLE_SOLID);
      ObjectSetInteger(0,name,OBJPROP_RAY_LEFT,false);
      ObjectSetInteger(0,name,OBJPROP_RAY_RIGHT,false);
      ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
      ObjectSetInteger(0,name,OBJPROP_SELECTED,false);
      ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
      ObjectSetInteger(0,name,OBJPROP_BACK,false);
   }
}


#define RAYYAN_HARMONIC_PREFIX "RAYYAN_HARM_"
struct HarmonicPivot { int shift; datetime time; double price; bool isHigh; };
bool harmonicNear(double value,double target,double tolerance){
   return(MathAbs(value-target)<=MathMax(0.015,tolerance)*target);
}
bool harmonicBetween(double value,double low,double high){
   return(value>=low && value<=high);
}
void clearHarmonicOverlay(){
   int total=ObjectsTotal(0,0,-1);
   for(int i=total-1;i>=0;i--){
      string name=ObjectName(0,i,0,-1);
      if(StringFind(name,RAYYAN_HARMONIC_PREFIX)==0) ObjectDelete(0,name);
   }
}
void harmonicTrend(string name,datetime t1,double p1,datetime t2,double p2,color c,int width=2){
   if(ObjectFind(0,name)<0) ObjectCreate(0,name,OBJ_TREND,0,t1,p1,t2,p2);
   else { ObjectMove(0,name,0,t1,p1); ObjectMove(0,name,1,t2,p2); }
   ObjectSetInteger(0,name,OBJPROP_COLOR,c);
   ObjectSetInteger(0,name,OBJPROP_WIDTH,width);
   ObjectSetInteger(0,name,OBJPROP_RAY_RIGHT,false);
   ObjectSetInteger(0,name,OBJPROP_RAY_LEFT,false);
   ObjectSetInteger(0,name,OBJPROP_BACK,false);
   ObjectSetInteger(0,name,OBJPROP_ZORDER,10);
   ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
}
void harmonicText(string name,datetime t,double p,string label,color c){
   if(ObjectFind(0,name)<0) ObjectCreate(0,name,OBJ_TEXT,0,t,p);
   else ObjectMove(0,name,0,t,p);
   ObjectSetString(0,name,OBJPROP_TEXT,label);
   ObjectSetInteger(0,name,OBJPROP_COLOR,c);
   ObjectSetInteger(0,name,OBJPROP_FONTSIZE,8);
   ObjectSetInteger(0,name,OBJPROP_ANCHOR,ANCHOR_LEFT_LOWER);
   ObjectSetInteger(0,name,OBJPROP_BACK,false);
   ObjectSetInteger(0,name,OBJPROP_ZORDER,10);
   ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
}
void harmonicZone(string name,datetime t1,double top,datetime t2,double bottom,color c){
   if(ObjectFind(0,name)<0) ObjectCreate(0,name,OBJ_RECTANGLE,0,t1,top,t2,bottom);
   else { ObjectMove(0,name,0,t1,top); ObjectMove(0,name,1,t2,bottom); }
   ObjectSetInteger(0,name,OBJPROP_COLOR,c);
   ObjectSetInteger(0,name,OBJPROP_STYLE,STYLE_SOLID);
   ObjectSetInteger(0,name,OBJPROP_WIDTH,1);
   ObjectSetInteger(0,name,OBJPROP_FILL,true);
   ObjectSetInteger(0,name,OBJPROP_BACK,true);
   ObjectSetInteger(0,name,OBJPROP_ZORDER,0);
   ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,name,OBJPROP_SELECTED,false);
   ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
}
void harmonicAppendDetection(string symbol,string pattern,string side,
                             datetime dTime,double x,double a,double b,double c,double d,
                             double rAB,double rBC,double rCD,double rAD,
                             double przLow,double przHigh,int h1){
   string file="RAYYAN_HARMONIC_DETECTIONS.csv";
   int h=FileOpen(file,FILE_READ|FILE_WRITE|FILE_CSV|FILE_ANSI|FILE_COMMON,';');
   if(h==INVALID_HANDLE)return;
   if(FileSize(h)==0)
      FileWrite(h,"event","time","symbol","timeframe","pattern","direction",
                "X","A","B","C","D","AB_XA","BC_AB","CD_BC","AD_XA",
                "PRZ_LOW","PRZ_HIGH","H1_STRUCTURE","evaluation");
   string key="RHY_"+symbol+"_"+IntegerToString((long)dTime);
   if(!GlobalVariableCheck(key)){
      FileSeek(h,0,SEEK_END);
      int digits=(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS);
      FileWrite(h,"DETECTED",TimeToString(TimeCurrent(),TIME_DATE|TIME_SECONDS),symbol,
         EnumToString(_Period),pattern,side,
         DoubleToString(x,digits),DoubleToString(a,digits),DoubleToString(b,digits),
         DoubleToString(c,digits),DoubleToString(d,digits),
         DoubleToString(rAB,4),DoubleToString(rBC,4),DoubleToString(rCD,4),DoubleToString(rAD,4),
         DoubleToString(przLow,digits),DoubleToString(przHigh,digits),
         (h1>0?"BULLISH":(h1<0?"BEARISH":"NEUTRAL")),"PENDING_MANUAL_REVIEW");
      GlobalVariableSet(key,(double)TimeCurrent());
   }
   FileClose(h);
}
void updateHarmonicOverlay(){
   if(!EnableHarmonicOverlay){ clearHarmonicOverlay(); return; }
   int depth=(int)MathMax(2,MathMin(8,HarmonicPivotDepth));
   int bars=(int)MathMax(80,MathMin(600,HarmonicLookbackBars));
   MqlRates rates[];
   ArraySetAsSeries(rates,true);
   int copied=CopyRates(_Symbol,_Period,0,bars,rates);
   if(copied<depth*2+30)return;
   HarmonicPivot pivots[];
   ArrayResize(pivots,0);
   // Closed bars only; a pivot is confirmed after depth bars on both sides.
   for(int i=depth+1;i<copied-depth;i++){
      bool hi=true,lo=true;
      for(int k=1;k<=depth;k++){
         if(rates[i].high<=rates[i-k].high || rates[i].high<rates[i+k].high)hi=false;
         if(rates[i].low>=rates[i-k].low || rates[i].low>rates[i+k].low)lo=false;
      }
      if(hi==lo)continue;
      HarmonicPivot p;
      p.shift=i;p.time=rates[i].time;p.isHigh=hi;p.price=(hi?rates[i].high:rates[i].low);
      int n=ArraySize(pivots);
      if(n>0&&pivots[n-1].isHigh==p.isHigh){
         bool replace=(p.isHigh?p.price>pivots[n-1].price:p.price<pivots[n-1].price);
         if(replace)pivots[n-1]=p;
      }else{ArrayResize(pivots,n+1);pivots[n]=p;}
   }
   // CopyRates is series-indexed (0 = newest), so pivots were collected newest-first.
   // Reverse once so X-A-B-C-D follows chronological time from left to right.
   for(int left=0,right=ArraySize(pivots)-1;left<right;left++,right--){
      HarmonicPivot swap=pivots[left];
      pivots[left]=pivots[right];
      pivots[right]=swap;
   }
   int n=ArraySize(pivots);
   if(n<5){clearHarmonicOverlay();return;}
   string pattern="";
   bool bullish=false;
   HarmonicPivot X,A,B,C,D;
   // Initialize all pivot fields before the search loop so every compiler path
   // has defined values, including early exits and incomplete pivot sequences.
   ZeroMemory(X);ZeroMemory(A);ZeroMemory(B);ZeroMemory(C);ZeroMemory(D);
   double xa=0,ab=0,bc=0,cd=0,ad=0,rAB=0,rBC=0,rCD=0,rAD=0;
   double tol=MathMax(0.03,MathMin(0.25,HarmonicRatioTolerance));
   // Search newest-to-oldest valid alternating five-pivot sequence. A newer
   // incomplete/invalid sequence must not hide the most recent valid pattern.
   for(int q=n-5;q>=0;q--){
      X=pivots[q];A=pivots[q+1];B=pivots[q+2];C=pivots[q+3];D=pivots[q+4];
      if(X.isHigh==A.isHigh||A.isHigh==B.isHigh||B.isHigh==C.isHigh||C.isHigh==D.isHigh)continue;
      xa=MathAbs(A.price-X.price);ab=MathAbs(B.price-A.price);
      bc=MathAbs(C.price-B.price);cd=MathAbs(D.price-C.price);ad=MathAbs(D.price-A.price);
      if(xa<=_Point*2||ab<=_Point*2||bc<=_Point*2)continue;
      rAB=ab/xa;rBC=bc/ab;rCD=cd/bc;rAD=ad/xa;
      bullish=(!X.isHigh&&A.isHigh&&!B.isHigh&&C.isHigh&&!D.isHigh);
      bool bearish=(X.isHigh&&!A.isHigh&&B.isHigh&&!C.isHigh&&D.isHigh);
      if(!bullish&&!bearish)continue;
      pattern="";
      if(harmonicNear(rAB,0.618,tol)&&harmonicBetween(rBC,0.382-tol,0.886+tol)&&
         harmonicBetween(rCD,1.27-tol,1.618+tol)&&harmonicNear(rAD,0.786,tol))pattern="GARTLEY";
      else if(harmonicBetween(rAB,0.382-tol,0.500+tol)&&harmonicBetween(rBC,0.382-tol,0.886+tol)&&
         harmonicBetween(rCD,1.618-tol,2.618+tol)&&harmonicNear(rAD,0.886,tol))pattern="BAT";
      else if(harmonicNear(rAB,0.786,tol)&&harmonicBetween(rBC,0.382-tol,0.886+tol)&&
         harmonicBetween(rCD,1.618-tol,2.240+tol)&&harmonicBetween(rAD,1.27-tol,1.618+tol))pattern="BUTTERFLY";
      else if(harmonicBetween(rAB,0.382-tol,0.618+tol)&&harmonicBetween(rBC,0.382-tol,0.886+tol)&&
         harmonicBetween(rCD,2.24-tol,3.618+tol)&&harmonicNear(rAD,1.618,tol))pattern="CRAB";
      if(pattern!="")break;
   }
   if(pattern==""){clearHarmonicOverlay();return;}
   // PRZ is the overlap of the XA retracement projection and the BC extension
   // projection. If they do not overlap, do not draw a fabricated PRZ.
   double xaRatio=0.786,bcRatio=1.618;
   if(pattern=="BAT"){xaRatio=0.886;bcRatio=2.0;}
   else if(pattern=="BUTTERFLY"){xaRatio=1.27;bcRatio=1.618;}
   else if(pattern=="CRAB"){xaRatio=1.618;bcRatio=2.618;}
   double xaTarget=(bullish?A.price-xa*xaRatio:A.price+xa*xaRatio);
   double bcTarget=(bullish?C.price-bc*bcRatio:C.price+bc*bcRatio);
   double halfXA=xa*MathMax(0.015,tol*0.5);
   double halfBC=bc*MathMax(0.015,tol*0.5);
   double xaLo=xaTarget-halfXA,xaHi=xaTarget+halfXA;
   double bcLo=bcTarget-halfBC,bcHi=bcTarget+halfBC;
   double przLow=MathMax(xaLo,bcLo),przHigh=MathMin(xaHi,bcHi);
   if(przLow>przHigh){
      // No overlap means no valid Potential Reversal Zone: never invent a target zone.
      clearHarmonicOverlay();
      return;
   }
   clearHarmonicOverlay();
   color c=(bullish?C'34,197,94':C'239,68,68');
   string side=(bullish?"BUY":"SELL"),tag=pattern+" "+side;
   harmonicTrend(RAYYAN_HARMONIC_PREFIX+"XA",X.time,X.price,A.time,A.price,c,2);
   harmonicTrend(RAYYAN_HARMONIC_PREFIX+"AB",A.time,A.price,B.time,B.price,c,2);
   harmonicTrend(RAYYAN_HARMONIC_PREFIX+"BC",B.time,B.price,C.time,C.price,c,2);
   harmonicTrend(RAYYAN_HARMONIC_PREFIX+"CD",C.time,C.price,D.time,D.price,c,2);
   harmonicText(RAYYAN_HARMONIC_PREFIX+"X",X.time,X.price,"X",clrGold);
   harmonicText(RAYYAN_HARMONIC_PREFIX+"A",A.time,A.price,"A",clrGold);
   harmonicText(RAYYAN_HARMONIC_PREFIX+"B",B.time,B.price,"B",clrGold);
   harmonicText(RAYYAN_HARMONIC_PREFIX+"C",C.time,C.price,"C",clrGold);
   harmonicText(RAYYAN_HARMONIC_PREFIX+"D",D.time,D.price,"D",clrGold);
   int h1=powerConfirmedSwingStructure(_Symbol,PERIOD_H1);
   string h1Text=(h1>0?"H1 BULLISH":(h1<0?"H1 BEARISH":"H1 NEUTRAL"));
   harmonicText(RAYYAN_HARMONIC_PREFIX+"TITLE",D.time,D.price,
      tag+" | "+h1Text+" | AB/XA "+DoubleToString(rAB,3)+
      " BC/AB "+DoubleToString(rBC,3)+" CD/BC "+DoubleToString(rCD,3)+
      " AD/XA "+DoubleToString(rAD,3),c);
   datetime rightTime=TimeCurrent()+(datetime)(PeriodSeconds(_Period)*18);
   harmonicZone(RAYYAN_HARMONIC_PREFIX+"PRZ",D.time,przHigh,rightTime,przLow,c);
   harmonicText(RAYYAN_HARMONIC_PREFIX+"PRZ_LABEL",rightTime,przHigh,
      "PRZ "+DoubleToString(przLow,_Digits)+" - "+DoubleToString(przHigh,_Digits),c);
   harmonicAppendDetection(_Symbol,pattern,side,D.time,X.price,A.price,B.price,C.price,D.price,
                           rAB,rBC,rCD,rAD,przLow,przHigh,h1);
   ChartRedraw(0);
}

void updateSR(){
   if(!onSR){
      ObjectDelete(0,"RAYYAN8_SR_RESISTANCE");
      ObjectDelete(0,"RAYYAN8_SR_SUPPORT");
      return;
   }
   int hi=iHighest(_Symbol,_Period,MODE_HIGH,SRLookbackBars,1);
   int lo=iLowest(_Symbol,_Period,MODE_LOW,SRLookbackBars,1);
   if(hi<0||lo<0)return;
   drawLevel("RAYYAN8_SR_RESISTANCE",iHigh(_Symbol,_Period,hi),clrTomato);
   drawLevel("RAYYAN8_SR_SUPPORT",iLow(_Symbol,_Period,lo),clrDeepSkyBlue);
}

void drawLevel(string name,double price,color c){
   if(ObjectFind(0,name)<0)ObjectCreate(0,name,OBJ_HLINE,0,0,price);
   ObjectSetDouble(0,name,OBJPROP_PRICE,price);
   ObjectSetInteger(0,name,OBJPROP_COLOR,c);
   ObjectSetInteger(0,name,OBJPROP_STYLE,STYLE_DASH);
   ObjectSetInteger(0,name,OBJPROP_WIDTH,1);
   ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
}

#define RAYYAN_FIBO_ZONE_PREFIX "RAYYAN8_FIBO_ZONE_"
void fiboZone(string name,datetime leftTime,datetime rightTime,double pA,double pB,color zoneColor){
   double top=MathMax(pA,pB),bottom=MathMin(pA,pB);
   if(ObjectFind(0,name)<0) ObjectCreate(0,name,OBJ_RECTANGLE,0,leftTime,top,rightTime,bottom);
   else { ObjectMove(0,name,0,leftTime,top); ObjectMove(0,name,1,rightTime,bottom); }
   ObjectSetInteger(0,name,OBJPROP_COLOR,zoneColor);
   ObjectSetInteger(0,name,OBJPROP_STYLE,STYLE_SOLID);
   ObjectSetInteger(0,name,OBJPROP_WIDTH,1);
   ObjectSetInteger(0,name,OBJPROP_FILL,true);
   ObjectSetInteger(0,name,OBJPROP_BACK,true);
   ObjectSetInteger(0,name,OBJPROP_ZORDER,0);
   ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,name,OBJPROP_SELECTED,false);
   ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
}
void clearFiboZones(){
   int total=ObjectsTotal(0,0,-1);
   for(int i=total-1;i>=0;i--){
      string name=ObjectName(0,i,0,-1);
      if(StringFind(name,RAYYAN_FIBO_ZONE_PREFIX)==0)ObjectDelete(0,name);
   }
}
void updateFibo(){
   // Fibonacci is a visual background layer only; it must never cover chart controls or trade information.
   if(!onFibo && !StandaloneD1Mode){
      ObjectDelete(0,"RAYYAN8_FIBO");clearFiboZones();return;
   }
   int depth=(int)MathMax(2,MathMin(8,HarmonicPivotDepth));
   int lookback=(int)MathMax(30,MathMin(600,FiboLookbackBars));
   int highShift=-1,lowShift=-1;
   // Use confirmed local swing pivots only, not arbitrary highest/lowest bars.
   // Series index 0 is newest, so the first confirmed pivot found is the latest.
   for(int i=depth+1;i<lookback-depth;i++){
      bool isHigh=true,isLow=true;
      double candidateHigh=iHigh(_Symbol,_Period,i);
      double candidateLow=iLow(_Symbol,_Period,i);
      for(int k=1;k<=depth;k++){
         if(candidateHigh<=iHigh(_Symbol,_Period,i-k) ||
            candidateHigh<iHigh(_Symbol,_Period,i+k))isHigh=false;
         if(candidateLow>=iLow(_Symbol,_Period,i-k) ||
            candidateLow>iLow(_Symbol,_Period,i+k))isLow=false;
      }
      if(isHigh&&highShift<0)highShift=i;
      if(isLow&&lowShift<0)lowShift=i;
      if(highShift>=0&&lowShift>=0)break;
   }
   if(highShift<0||lowShift<0||highShift==lowShift)return;
   datetime th=iTime(_Symbol,_Period,highShift),tl=iTime(_Symbol,_Period,lowShift);
   double ph=iHigh(_Symbol,_Period,highShift),pl=iLow(_Symbol,_Period,lowShift);
   if(th<=0||tl<=0||ph<=pl)return;
   // Anchor 0% at the most recent confirmed swing extreme.
   bool highIsRecent=(th>tl);
   datetime t1=highIsRecent?th:tl;
   datetime t2=highIsRecent?tl:th;
   double p1=highIsRecent?ph:pl;
   double p2=highIsRecent?pl:ph;
   if(ObjectFind(0,"RAYYAN8_FIBO")<0)
      ObjectCreate(0,"RAYYAN8_FIBO",OBJ_FIBO,0,t1,p1,t2,p2);
   else{
      ObjectMove(0,"RAYYAN8_FIBO",0,t1,p1);
      ObjectMove(0,"RAYYAN8_FIBO",1,t2,p2);
   }
   ObjectSetInteger(0,"RAYYAN8_FIBO",OBJPROP_COLOR,clrGold);
   ObjectSetInteger(0,"RAYYAN8_FIBO",OBJPROP_RAY_RIGHT,true);
   ObjectSetInteger(0,"RAYYAN8_FIBO",OBJPROP_BACK,true);
   ObjectSetInteger(0,"RAYYAN8_FIBO",OBJPROP_ZORDER,0);
   ObjectSetInteger(0,"RAYYAN8_FIBO",OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,"RAYYAN8_FIBO",OBJPROP_SELECTED,false);
   ObjectSetInteger(0,"RAYYAN8_FIBO",OBJPROP_HIDDEN,true);
   // Retracement bands: colored areas are drawn behind candles, Fibonacci lines and all foreground UI.
   double levels[]={0.0,0.236,0.382,0.5,0.618,0.786,1.0,-0.272};
   string labels[]={"0","23.6","38.2","50","61.8","78.6","100","127.2 TP2"};
   for(int i=0;i<8;i++){
      ObjectSetDouble(0,"RAYYAN8_FIBO",OBJPROP_LEVELVALUE,i,levels[i]);
      ObjectSetString(0,"RAYYAN8_FIBO",OBJPROP_LEVELTEXT,i,labels[i]);
   }
   datetime leftTime=(datetime)MathMin((long)t1,(long)t2);
   datetime rightTime=TimeCurrent()+(datetime)(PeriodSeconds(_Period)*24);
   double p236=p1+(p2-p1)*0.236;
   double p382=p1+(p2-p1)*0.382;
   double p500=p1+(p2-p1)*0.500;
   double p618=p1+(p2-p1)*0.618;
   double p786=p1+(p2-p1)*0.786;
   fiboZone(RAYYAN_FIBO_ZONE_PREFIX+"236_382",leftTime,rightTime,p236,p382,C'40,90,150');
   fiboZone(RAYYAN_FIBO_ZONE_PREFIX+"382_500",leftTime,rightTime,p382,p500,C'35,120,115');
   fiboZone(RAYYAN_FIBO_ZONE_PREFIX+"500_618",leftTime,rightTime,p500,p618,C'150,115,35');
   fiboZone(RAYYAN_FIBO_ZONE_PREFIX+"618_786",leftTime,rightTime,p618,p786,C'145,75,55');
}


/* =========================================================================
   SMART AUTO-POWERFULL -- isolated M5 distribution / dual LIMIT strategy.
   Separate magic number and /power_config + /power_state endpoints. Legacy
   /next, /ack, /state and RAYYAN_MAGIC order handling remain independent.
   ========================================================================= */

bool powerGatewayGet(string path,int &httpCode,string &body,string &diagnostic,int timeoutMs){
   httpCode=-1; body=""; diagnostic="";
   string base=GatewayUrl;
   while(StringLen(base)>0 && StringSubstr(base,StringLen(base)-1,1)=="/")
      base=StringSubstr(base,0,StringLen(base)-1);
   if(StringFind(base,"http://")!=0 && StringFind(base,"https://")!=0){
      diagnostic="GatewayUrl must start with http:// or https://";
      return false;
   }
   string responseHeaders="";
   char requestData[];
   char responseData[];
   ResetLastError();
   int status=WebRequest("GET",base+path,"","",timeoutMs,
                         requestData,0,responseData,responseHeaders);
   int err=GetLastError();
   if(status==-1 || status==1001){
      diagnostic="POWERFULL WebRequest failed err="+IntegerToString(err);
      return false;
   }
   httpCode=status;
   body=CharArrayToString(responseData,0,ArraySize(responseData),CP_UTF8);
   return (status>=100 && status<=599);
}

bool powerRefreshConfig(int index){
   if(index<0||index>=ArraySize(powerSymbols))return false;
   int code=-1; string body="",diagnostic="";
   bool received=powerGatewayGet("/power_config?symbol="+urlEncode(powerSymbols[index]),
                                 code,body,diagnostic,POWERFULL_CONFIG_TIMEOUT_MS);
   powerLastGatewayRequestMs=GetTickCount();
   if(!received||code!=200){
      if(TimeCurrent()-powerLastDiag>=10){
         powerLastDiag=TimeCurrent();
         Print("POWERFULL CONFIG ERROR symbol=",powerSymbols[index],
               " code=",code," detail=",diagnostic);
      }
      return false;
   }
   if(field(body,"symbol")!=powerSymbols[index]){
      Print("POWERFULL CONFIG INVALID symbol=",powerSymbols[index]," body=",body);
      return false;
   }
   string symbol=powerSymbols[index];
   double oldPipSize=powerCfg[index].pipSize;
   double lot=StringToDouble(field(body,"lot"));
   double pip=StringToDouble(field(body,"pip"));
   double stop=StringToDouble(field(body,"stopPips"));
   string reason=field(body,"reason");
   bool requested=(field(body,"enabled")=="1");
   string buyFlag=field(body,"buyLimit");
   string sellFlag=field(body,"sellLimit");
   string reforecastFlag=field(body,"reforecast");
   string quickProfitFlag=field(body,"quickProfit");
   string crossCandleFlag=field(body,"crossCandleHold");
   string maxPendingAtrText=field(body,"maxPendingATR");
   string minHoldText=field(body,"minHoldCandles");
   string reversalAtrText=field(body,"reversalATRFactor");
   string minProfitLockText=field(body,"minProfitLockPoints");
   string lotStepText=field(body,"lotStep");
   string minDistanceText=field(body,"minDistancePoints");
   string deviationText=field(body,"deviationPoints");
   string slEntry1Text=field(body,"slEntry1Points");
   string slEntry2Text=field(body,"slEntry2Points");
   string pendingLimitFlag=field(body,"pendingLimit");
   string maxLayersText=field(body,"maxLayers");
   bool pendingLimitEnabled=(pendingLimitFlag=="1");
   int maxLayers=(maxLayersText==""?3:(int)StringToInteger(maxLayersText));
   bool buyEnabled=(buyFlag==""||buyFlag=="1");
   bool sellEnabled=(sellFlag==""||sellFlag=="1");
   bool reforecastEnabled=(reforecastFlag==""||reforecastFlag=="1");
   bool quickProfitEnabled=(quickProfitFlag==""||quickProfitFlag=="1");
   bool crossCandleEnabled=(crossCandleFlag==""||crossCandleFlag=="1");
   double maxPendingAtr=(maxPendingAtrText==""?1.5:StringToDouble(maxPendingAtrText));
   int minHold=(minHoldText==""?2:(int)StringToInteger(minHoldText));
   double reversalAtr=(reversalAtrText==""?0.25:StringToDouble(reversalAtrText));
   int minProfitLock=(minProfitLockText==""?5:(int)StringToInteger(minProfitLockText));
   double lotStep=(lotStepText==""?0.01:StringToDouble(lotStepText));
   int minDistance=(minDistanceText==""?30:(int)StringToInteger(minDistanceText));
   int deviation=(deviationText==""?20:(int)StringToInteger(deviationText));
   int slEntry1=(slEntry1Text==""?-1:(int)StringToInteger(slEntry1Text));
   int slEntry2=(slEntry2Text==""?-1:(int)StringToInteger(slEntry2Text));
   bool usePointStops=(slEntry1Text!=""&&slEntry2Text!="");
   double minLot=SymbolInfoDouble(symbol,SYMBOL_VOLUME_MIN);
   if(minLot<=0.0)minLot=(symbol=="XAUUSDm"?0.01:0.10);
   bool valid=MathIsValidNumber(lot)&&lot+1e-8>=minLot
      &&MathIsValidNumber(pip)&&pip>0.0
      &&MathIsValidNumber(stop)&&stop>=0.0
      &&MathIsValidNumber(lotStep)&&lotStep>0.0
      &&minDistance>=0&&minDistance<=100000
      &&deviation>=0&&deviation<=10000
      &&(!usePointStops||(slEntry1>=0&&slEntry2>=0))
      &&MathIsValidNumber(maxPendingAtr)&&maxPendingAtr>=0.5&&maxPendingAtr<=5.0
      &&minHold>=0&&minHold<=12
      &&MathIsValidNumber(reversalAtr)&&reversalAtr>=0.05&&reversalAtr<=2.0
      &&minProfitLock>=0&&minProfitLock<=100000
      &&maxLayers>=1&&maxLayers<=5;
   powerCfg[index].buyLimitEnabled=buyEnabled;
   powerCfg[index].sellLimitEnabled=sellEnabled;
   powerCfg[index].autoReforecast=reforecastEnabled;
   powerCfg[index].quickProfitClose=quickProfitEnabled;
   powerCfg[index].crossCandleHold=crossCandleEnabled;
   powerCfg[index].maxPendingDistanceATR=maxPendingAtr;
   powerCfg[index].minHoldCandles=minHold;
   powerCfg[index].reversalATRFactor=reversalAtr;
   powerCfg[index].minProfitLockPoints=minProfitLock;
   powerCfg[index].lotStep=lotStep;
   powerCfg[index].minDistancePoints=minDistance;
   powerCfg[index].deviationPoints=deviation;
   powerCfg[index].slEntry1Points=(slEntry1<0?0:slEntry1);
   powerCfg[index].slEntry2Points=(slEntry2<0?0:slEntry2);
   powerCfg[index].usePointStops=usePointStops;
   powerCfg[index].pendingLimitEnabled=pendingLimitEnabled;
   powerCfg[index].maxLayers=maxLayers;
   powerCfg[index].enabled=requested&&valid;
   powerCfg[index].lot=lot;
   powerCfg[index].pipSize=pip;
   powerCfg[index].stopPips=stop;
   powerCfg[index].reason=(reason!=""?reason:(!requested?"DISABLED":(valid?"READY":"CONFIG_INVALID")));
   powerConfigReceivedMs[index]=GetTickCount();
   if(valid&&MathAbs(pip-oldPipSize)>1e-12){
      powerModelGood[index]=false;
      powerModelBuiltAtMs[index]=0;
      powerLastModelAttemptMs[index]=0;
   }
   return true;
}

bool powerConfigFresh(int index){
   if(index<0||index>=ArraySize(powerSymbols)||powerConfigReceivedMs[index]==0)return false;
   return (uint)(GetTickCount()-powerConfigReceivedMs[index])<=10000;
}

void managePowerfullAllMarkets(bool pollConfig){
   powerAllowGatewayCalls=pollConfig;
   powerFastTickOnly=!pollConfig;
   uint nowMs=GetTickCount();
   if(pollConfig&&(powerLastConfigPollMs==0||
      (uint)(nowMs-powerLastConfigPollMs)>=1000)){
      powerLastConfigPollMs=nowMs;
      int index=powerConfigRoundRobin;
      powerConfigRoundRobin=(powerConfigRoundRobin+1)%ArraySize(powerSymbols);
      powerRefreshConfig(index);
   }
   for(int i=0;i<ArraySize(powerSymbols);i++)managePowerfullSymbol(i);
   powerFastTickOnly=false;
   powerAllowGatewayCalls=false;
}

bool powerBuildModel(int index){
   powerModelGood[index]=false;
   string symbol=powerSymbols[index];
   double pip=powerCfg[index].pipSize;
   if(pip<=0.0)return false;
   MqlRates rates[];
   ArraySetAsSeries(rates,true);
   ResetLastError();
   int copied=CopyRates(symbol,PERIOD_M5,1,5,rates);
   if(copied<3){
      powerHistorySamples[index]=MathMax(0,copied);
      powerHistoryDays[index]=0;
      Print("POWERFULL FORECAST WAIT symbol=",symbol," completedM5=",copied," required=3 err=",GetLastError());
      return false;
   }
   double rangeSum=0.0;
   int used=0;
   for(int i=0;i<copied&&used<5;i++){
      double h=rates[i].high,l=rates[i].low,o=rates[i].open,cl=rates[i].close;
      if(rates[i].time<=0||h<=0.0||l<=0.0||h<l||o<=0.0||cl<=0.0)continue;
      double candleRange=h-l;
      if(!MathIsValidNumber(candleRange)||candleRange<=0.0)continue;
      rangeSum+=candleRange;
      used++;
   }
   powerHistorySamples[index]=used;
   powerHistoryDays[index]=0;
   if(used<3)return false;
   double projectedRange=rangeSum/(double)used;
   if(!MathIsValidNumber(projectedRange)||projectedRange<=0.0)return false;
   powerBaseRangePips[index]=projectedRange/pip;
   powerForecastRangePips[index]=projectedRange/pip;
   powerUpperWickPips[index]=(projectedRange*0.5)/pip;
   powerLowerWickPips[index]=(projectedRange*0.5)/pip;
   powerUpperShare[index]=0.50;
   powerModelGood[index]=true;
   powerModelBuiltAtMs[index]=GetTickCount();
   Print("POWERFULL SIMPLE M5 FORECAST symbol=",symbol," completedBars=",used,
         " averageRange=",DoubleToString(projectedRange,(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS)),
         " centeredOnCurrentM5Open=YES");
   return true;
}
void powerProjectBounds(int index,double candleAnchor){
   if(index<0||index>=ArraySize(powerSymbols))return;
   double pip=powerCfg[index].pipSize;
   double range=powerForecastRangePips[index]*pip;
   if(pip<=0.0||candleAnchor<=0.0||range<=0.0)return;
   double projectedLow=candleAnchor-range*0.5;
   powerProjectedLow[index]=projectedLow+range*0.001;
   powerProjectedHigh[index]=projectedLow+range*0.989;
}
string powerShortSymbol(string symbol){
   if(symbol=="XAUUSDm")return "XAU";
   if(symbol=="BTCUSDm")return "BTC";
   if(symbol=="ETHUSDm")return "ETH";
   return "UNK";
}

datetime powerOrderBarFromComment(string comment){
   string parts[];
   int count=StringSplit(comment,'-',parts);
   if(count<4||parts[0]!="PWR")return 0;
   return (datetime)StringToInteger(parts[2]);
}

int powerPendingCount(string symbol){
   int count=0;
   for(int i=OrdersTotal()-1;i>=0;i--){
      ulong ticket=OrderGetTicket(i);
      if(ticket==0)continue;
      if(OrderGetString(ORDER_SYMBOL)!=symbol)continue;
      if((long)OrderGetInteger(ORDER_MAGIC)!=POWERFULL_MAGIC)continue;
      ENUM_ORDER_TYPE type=(ENUM_ORDER_TYPE)OrderGetInteger(ORDER_TYPE);
      if(type==ORDER_TYPE_BUY_LIMIT||type==ORDER_TYPE_SELL_LIMIT||
         type==ORDER_TYPE_BUY_STOP||type==ORDER_TYPE_SELL_STOP||
         type==ORDER_TYPE_BUY_STOP_LIMIT||type==ORDER_TYPE_SELL_STOP_LIMIT)count++;
   }
   return count;
}

int powerPositionCount(string symbol){
   int count=0;
   for(int i=PositionsTotal()-1;i>=0;i--){
      ulong ticket=PositionGetTicket(i);
      if(ticket==0)continue;
      if(PositionGetString(POSITION_SYMBOL)!=symbol)continue;
      if((long)PositionGetInteger(POSITION_MAGIC)!=POWERFULL_MAGIC)continue;
      count++;
   }
   return count;
}

bool powerHasPendingOnBar(string symbol,datetime barTime){
   for(int i=OrdersTotal()-1;i>=0;i--){
      ulong ticket=OrderGetTicket(i);
      if(ticket==0)continue;
      if(OrderGetString(ORDER_SYMBOL)!=symbol)continue;
      if((long)OrderGetInteger(ORDER_MAGIC)!=POWERFULL_MAGIC)continue;
      ENUM_ORDER_TYPE type=(ENUM_ORDER_TYPE)OrderGetInteger(ORDER_TYPE);
      if(type!=ORDER_TYPE_BUY_LIMIT&&type!=ORDER_TYPE_SELL_LIMIT)continue;
      if(powerOrderBarFromComment(OrderGetString(ORDER_COMMENT))==barTime)return true;
   }
   return false;
}

bool powerCancelPendingForSymbol(string symbol){
   int symbolIndex=-1;
   for(int s=0;s<ArraySize(powerSymbols);s++)if(powerSymbols[s]==symbol){symbolIndex=s;break;}
   uint nowMs=GetTickCount();
   if(symbolIndex>=0&&powerLastCancelAttemptMs[symbolIndex]!=0&&
      (uint)(nowMs-powerLastCancelAttemptMs[symbolIndex])<300)
      return powerPendingCount(symbol)==0;
   if(symbolIndex>=0)powerLastCancelAttemptMs[symbolIndex]=nowMs;
   powerTrade.SetExpertMagicNumber(POWERFULL_MAGIC);
   for(int i=OrdersTotal()-1;i>=0;i--){
      ulong ticket=OrderGetTicket(i);
      if(ticket==0)continue;
      if(OrderGetString(ORDER_SYMBOL)!=symbol)continue;
      if((long)OrderGetInteger(ORDER_MAGIC)!=POWERFULL_MAGIC)continue;
      ENUM_ORDER_TYPE type=(ENUM_ORDER_TYPE)OrderGetInteger(ORDER_TYPE);
      bool pending=(type==ORDER_TYPE_BUY_LIMIT||type==ORDER_TYPE_SELL_LIMIT||
                    type==ORDER_TYPE_BUY_STOP||type==ORDER_TYPE_SELL_STOP||
                    type==ORDER_TYPE_BUY_STOP_LIMIT||type==ORDER_TYPE_SELL_STOP_LIMIT);
      if(!pending)continue;
      ResetLastError();
      bool deleted=powerTrade.OrderDelete(ticket);
      uint rc=powerTrade.ResultRetcode();
      if(!deleted||rc!=TRADE_RETCODE_DONE)
         Print("POWERFULL CANCEL FAILED symbol=",symbol," ticket=",ticket,
               " retcode=",rc," desc=",powerTrade.ResultRetcodeDescription()," err=",GetLastError());
      else Print("POWERFULL CANCEL OK symbol=",symbol," ticket=",ticket);
   }
   return powerPendingCount(symbol)==0;
}
bool powerHasDisabledPending(string symbol,bool allowBuy,bool allowSell){
   for(int i=OrdersTotal()-1;i>=0;i--){
      ulong ticket=OrderGetTicket(i);
      if(ticket==0)continue;
      if(OrderGetString(ORDER_SYMBOL)!=symbol)continue;
      if((long)OrderGetInteger(ORDER_MAGIC)!=POWERFULL_MAGIC)continue;
      ENUM_ORDER_TYPE type=(ENUM_ORDER_TYPE)OrderGetInteger(ORDER_TYPE);
      if(((type==ORDER_TYPE_BUY_LIMIT||type==ORDER_TYPE_BUY_STOP)&&!allowBuy)||
         ((type==ORDER_TYPE_SELL_LIMIT||type==ORDER_TYPE_SELL_STOP)&&!allowSell))
         return true;
   }
   return false;
}

bool powerCancelDisabledPending(string symbol,bool allowBuy,bool allowSell){
   int symbolIndex=-1;
   for(int s=0;s<ArraySize(powerSymbols);s++)if(powerSymbols[s]==symbol){symbolIndex=s;break;}
   uint nowMs=GetTickCount();
   if(symbolIndex>=0&&powerLastCancelAttemptMs[symbolIndex]!=0&&
      (uint)(nowMs-powerLastCancelAttemptMs[symbolIndex])<300)
      return !powerHasDisabledPending(symbol,allowBuy,allowSell);
   if(symbolIndex>=0)powerLastCancelAttemptMs[symbolIndex]=nowMs;
   powerTrade.SetExpertMagicNumber(POWERFULL_MAGIC);
   for(int i=OrdersTotal()-1;i>=0;i--){
      ulong ticket=OrderGetTicket(i);
      if(ticket==0)continue;
      if(OrderGetString(ORDER_SYMBOL)!=symbol)continue;
      if((long)OrderGetInteger(ORDER_MAGIC)!=POWERFULL_MAGIC)continue;
      ENUM_ORDER_TYPE type=(ENUM_ORDER_TYPE)OrderGetInteger(ORDER_TYPE);
      if(!(((type==ORDER_TYPE_BUY_LIMIT||type==ORDER_TYPE_BUY_STOP)&&!allowBuy)||
           ((type==ORDER_TYPE_SELL_LIMIT||type==ORDER_TYPE_SELL_STOP)&&!allowSell)))continue;
      ResetLastError();
      bool deleted=powerTrade.OrderDelete(ticket);
      uint rc=powerTrade.ResultRetcode();
      if(!deleted||rc!=TRADE_RETCODE_DONE)
         Print("POWERFULL DISABLED-SIDE CANCEL FAILED symbol=",symbol," ticket=",ticket,
               " retcode=",rc," desc=",powerTrade.ResultRetcodeDescription()," err=",GetLastError());
      else Print("POWERFULL DISABLED-SIDE CANCEL OK symbol=",symbol," ticket=",ticket);
   }
   return !powerHasDisabledPending(symbol,allowBuy,allowSell);
}

bool powerHasPendingSide(string symbol,bool buySide){
   for(int i=OrdersTotal()-1;i>=0;i--){
      ulong ticket=OrderGetTicket(i);
      if(ticket==0)continue;
      if(OrderGetString(ORDER_SYMBOL)!=symbol)continue;
      if((long)OrderGetInteger(ORDER_MAGIC)!=POWERFULL_MAGIC)continue;
      ENUM_ORDER_TYPE type=(ENUM_ORDER_TYPE)OrderGetInteger(ORDER_TYPE);
      bool existingBuy=(type==ORDER_TYPE_BUY_LIMIT||type==ORDER_TYPE_BUY_STOP);
      bool pending=(type==ORDER_TYPE_BUY_LIMIT||type==ORDER_TYPE_BUY_STOP||
                    type==ORDER_TYPE_SELL_LIMIT||type==ORDER_TYPE_SELL_STOP);
      if(pending&&existingBuy==buySide)return true;
   }
   return false;
}

bool powerCancelDistantPendings(int index,const MqlTick &tick){
   if(index<0||index>=ArraySize(powerSymbols))return false;
   string symbol=powerSymbols[index];
   uint nowMs=GetTickCount();
   if(powerLastDistanceCancelAttemptMs[index]!=0&&
      (uint)(nowMs-powerLastDistanceCancelAttemptMs[index])<250)
      return true;
   powerLastDistanceCancelAttemptMs[index]=nowMs;
   double atr=powerAtrPrice(index);
   if(atr<=0.0)atr=powerForecastRangePips[index]*powerCfg[index].pipSize;
   if(atr<=0.0||powerCfg[index].maxPendingDistanceATR<=0.0)return true;
   double maxDistance=atr*powerCfg[index].maxPendingDistanceATR;
   bool allSafe=true;
   powerTrade.SetExpertMagicNumber(POWERFULL_MAGIC);
   for(int i=OrdersTotal()-1;i>=0;i--){
      ulong ticket=OrderGetTicket(i);
      if(ticket==0)continue;
      if(OrderGetString(ORDER_SYMBOL)!=symbol)continue;
      if((long)OrderGetInteger(ORDER_MAGIC)!=POWERFULL_MAGIC)continue;
      ENUM_ORDER_TYPE type=(ENUM_ORDER_TYPE)OrderGetInteger(ORDER_TYPE);
      bool buy=(type==ORDER_TYPE_BUY_LIMIT||type==ORDER_TYPE_BUY_STOP);
      bool sell=(type==ORDER_TYPE_SELL_LIMIT||type==ORDER_TYPE_SELL_STOP);
      if(!buy&&!sell)continue;
      double orderPrice=OrderGetDouble(ORDER_PRICE_OPEN);
      double marketPrice=(buy?tick.ask:tick.bid);
      double distance=MathAbs(orderPrice-marketPrice);
      if(distance<=maxDistance)continue;
      ResetLastError();
      bool deleted=powerTrade.OrderDelete(ticket);
      uint rc=powerTrade.ResultRetcode();
      if(!deleted||rc!=TRADE_RETCODE_DONE){
         allSafe=false;
         Print("POWERFULL DISTANT PENDING CANCEL FAILED symbol=",symbol," ticket=",ticket,
               " distancePts=",DoubleToString(distance/SymbolInfoDouble(symbol,SYMBOL_POINT),1),
               " maxATR=",DoubleToString(powerCfg[index].maxPendingDistanceATR,2),
               " retcode=",rc," desc=",powerTrade.ResultRetcodeDescription()," err=",GetLastError());
      }else{
         Print("POWERFULL DISTANT PENDING CANCEL OK symbol=",symbol," ticket=",ticket,
               " distancePts=",DoubleToString(distance/SymbolInfoDouble(symbol,SYMBOL_POINT),1),
               " maxATR=",DoubleToString(powerCfg[index].maxPendingDistanceATR,2));
      }
   }
   return allSafe;
}
double powerRoundToTick(string symbol,double price){
   double step=SymbolInfoDouble(symbol,SYMBOL_TRADE_TICK_SIZE);
   double point=SymbolInfoDouble(symbol,SYMBOL_POINT);
   int digits=(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS);
   if(step<=0.0)step=point;
   if(step<=0.0)return 0.0;
   return NormalizeDouble(MathRound(price/step)*step,digits);
}

double powerFloorToTick(string symbol,double price){
   double step=SymbolInfoDouble(symbol,SYMBOL_TRADE_TICK_SIZE);
   double point=SymbolInfoDouble(symbol,SYMBOL_POINT);
   int digits=(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS);
   if(step<=0.0)step=point;
   if(step<=0.0)return 0.0;
   return NormalizeDouble(MathFloor(price/step+1e-10)*step,digits);
}

double powerCeilToTick(string symbol,double price){
   double step=SymbolInfoDouble(symbol,SYMBOL_TRADE_TICK_SIZE);
   double point=SymbolInfoDouble(symbol,SYMBOL_POINT);
   int digits=(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS);
   if(step<=0.0)step=point;
   if(step<=0.0)return 0.0;
   return NormalizeDouble(MathCeil(price/step-1e-10)*step,digits);
}





double powerAtrPrice(int index){
   if(index<0||index>=ArraySize(powerSymbols))return 0.0;
   if(powerAtrHandles[index]==INVALID_HANDLE){
      if(!SymbolSelect(powerSymbols[index],true))return 0.0;
      powerAtrHandles[index]=iATR(powerSymbols[index],PERIOD_M5,14);
      if(powerAtrHandles[index]==INVALID_HANDLE)return 0.0;
   }
   double buffer[1];
   if(CopyBuffer(powerAtrHandles[index],0,1,1,buffer)!=1)return 0.0;
   if(!MathIsValidNumber(buffer[0])||buffer[0]<=0.0)return 0.0;
   return buffer[0];
}

bool powerPlacePendingSide(int index,bool buySide,datetime barTime,const MqlTick &tick,double target){
   if(index<0||index>=ArraySize(powerSymbols))return false;
   string symbol=powerSymbols[index];
   double pip=powerCfg[index].pipSize,lot=powerCfg[index].lot,stopPips=powerCfg[index].stopPips;
   if(!powerModelGood[index]||pip<=0.0||powerForecastRangePips[index]<=0.0||target<=0.0)return false;
   if(powerHasPendingSide(symbol,buySide))return true;
   ENUM_ACCOUNT_MARGIN_MODE marginMode=(ENUM_ACCOUNT_MARGIN_MODE)AccountInfoInteger(ACCOUNT_MARGIN_MODE);
   bool hedgeAllowed=(AccountInfoInteger(ACCOUNT_HEDGE_ALLOWED)!=0);
   if(marginMode!=ACCOUNT_MARGIN_MODE_RETAIL_HEDGING||!hedgeAllowed){
      powerPublishState(index,"BLOCKED_NETTING_ACCOUNT",
         "POWERFULL requires MT5 hedging mode with opposite positions allowed; legacy order paths untouched",barTime);
      return false;
   }
   if(!TerminalInfoInteger(TERMINAL_CONNECTED)||!TerminalInfoInteger(TERMINAL_TRADE_ALLOWED)
      ||!MQLInfoInteger(MQL_TRADE_ALLOWED)||!AccountInfoInteger(ACCOUNT_TRADE_ALLOWED)){
      powerPublishState(index,"BLOCKED_TRADING_DISABLED","Terminal/account trading permission unavailable",barTime);
      return false;
   }
   double point=SymbolInfoDouble(symbol,SYMBOL_POINT);
   double tickSize=SymbolInfoDouble(symbol,SYMBOL_TRADE_TICK_SIZE);
   double stopPoints=(double)SymbolInfoInteger(symbol,SYMBOL_TRADE_STOPS_LEVEL);
   double brokerMin=stopPoints*point;
   if(point<=0.0||tickSize<=0.0){
      powerPublishState(index,"BLOCKED_SYMBOL_SPEC","SYMBOL_POINT/TICK_SIZE invalid",barTime);
      return false;
   }
   // POWERFULL only places LIMIT orders; it never converts a level to STOP.
   double gap=MathMax((double)powerCfg[index].minDistancePoints,stopPoints+1.0)*point;
   ENUM_ORDER_TYPE type=(buySide?ORDER_TYPE_BUY_LIMIT:ORDER_TYPE_SELL_LIMIT);
   double entry=(buySide?powerFloorToTick(symbol,target):powerCeilToTick(symbol,target));
   if(entry<=0.0||(buySide&&entry>=tick.ask-gap)||(!buySide&&entry<=tick.bid+gap)){
      powerPublishState(index,"BLOCKED_ENTRY_GEOMETRY","Projected LIMIT level crossed or inside broker minimum distance",barTime);
      return false;
   }
   int configuredSLPoints=(buySide?powerCfg[index].slEntry1Points:powerCfg[index].slEntry2Points);
   double stopDistance=(powerCfg[index].usePointStops?(double)configuredSLPoints*point:stopPips*pip);
   if(stopDistance>0.0&&stopDistance+1e-10<brokerMin+tickSize){
      powerPublishState(index,"BLOCKED_SL_TOO_CLOSE","Broker stop level exceeds configured POWERFULL loss guard",barTime);
      return false;
   }
   double minLot=SymbolInfoDouble(symbol,SYMBOL_VOLUME_MIN);
   double maxLot=SymbolInfoDouble(symbol,SYMBOL_VOLUME_MAX);
   double step=SymbolInfoDouble(symbol,SYMBOL_VOLUME_STEP);
   if(minLot<=0.0||maxLot<minLot||step<=0.0||lot+1e-8<minLot||lot>maxLot+1e-8){
      powerPublishState(index,"BLOCKED_LOT","configured lot does not match broker volume constraints",barTime);
      return false;
   }
   lot=MathFloor((lot+1e-9)/step)*step;
   lot=NormalizeDouble(lot,8);
   if(lot+1e-8<minLot){
      powerPublishState(index,"BLOCKED_LOT","rounded volume below broker minimum",barTime);
      return false;
   }
   double sl=0.0;
   if(stopDistance>0.0)sl=(buySide?powerFloorToTick(symbol,entry-stopDistance):powerCeilToTick(symbol,entry+stopDistance));
   datetime expiry=barTime+PeriodSeconds(PERIOD_M5);
   if(expiry<=TimeCurrent()){
      powerPublishState(index,"BLOCKED_EXPIRY","M5 candle expired before LIMIT placement",barTime);
      return false;
   }
   string comment="PWR-"+powerShortSymbol(symbol)+"-"+IntegerToString((long)barTime)+(buySide?"-B":"-S");
   powerTrade.SetExpertMagicNumber(POWERFULL_MAGIC);
   powerTrade.SetDeviationInPoints(powerCfg[index].deviationPoints);
   powerTrade.SetTypeFillingBySymbol(symbol);
   powerTrade.SetAsyncMode(false);
   ResetLastError();
   bool ok=false;
   if(type==ORDER_TYPE_BUY_LIMIT)
      ok=powerTrade.BuyLimit(lot,entry,symbol,sl,0.0,ORDER_TIME_SPECIFIED,expiry,comment);
   else
      ok=powerTrade.SellLimit(lot,entry,symbol,sl,0.0,ORDER_TIME_SPECIFIED,expiry,comment);
   uint rc=powerTrade.ResultRetcode();
   if(!ok||(rc!=TRADE_RETCODE_PLACED&&rc!=TRADE_RETCODE_DONE)){
      powerPublishState(index,"PENDING_REJECTED",EnumToString(type)+" retcode="+IntegerToString((int)rc)+
         " "+powerTrade.ResultRetcodeDescription(),barTime);
      Print("POWERFULL PENDING FAILED symbol=",symbol," type=",EnumToString(type),
         " entry=",DoubleToString(entry,(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS)),
         " retcode=",rc," desc=",powerTrade.ResultRetcodeDescription()," err=",GetLastError());
      return false;
   }
   powerLastSeedBar[index]=barTime;
   Print("POWERFULL PENDING PLACED symbol=",symbol," side=",EnumToString(type),
      " entry=",DoubleToString(entry,(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS)),
      " lot=",DoubleToString(lot,2)," SL=",DoubleToString(sl,(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS)),
      " TP=OFF expiry=",TimeToString(expiry,TIME_DATE|TIME_MINUTES));
   powerPublishState(index,"PENDING_PLACED",EnumToString(type)+" at projected range level; expires at M5 close",barTime);
   return true;
}
// Build a fixed PIP-distance SL; PIP size is explicitly configured per symbol.
bool powerBuildPipStopLoss(string symbol,int side,double entryPrice,const MqlTick &tick,
                           double requestedPips,double pipSize,double &slPrice,double &slDistance,string &detail){
   slPrice=0.0;slDistance=0.0;detail="";
   double point=SymbolInfoDouble(symbol,SYMBOL_POINT),tickSize=SymbolInfoDouble(symbol,SYMBOL_TRADE_TICK_SIZE);
   if(point<=0.0||tickSize<=0.0||entryPrice<=0.0||tick.bid<=0.0||tick.ask<tick.bid||
      !MathIsValidNumber(requestedPips)||requestedPips<=0.0||!MathIsValidNumber(pipSize)||pipSize<=0.0){
      detail="Invalid PIP input, quote, or broker tick geometry";return false;
   }
   double requestedDistance=requestedPips*pipSize;
   if(!MathIsValidNumber(requestedDistance)||requestedDistance<=0.0){detail="Requested PIP distance is invalid";return false;}
   long distanceTicks=(long)MathFloor(requestedDistance/tickSize+1e-10);
   if(distanceTicks<1){detail="Requested PIP distance is smaller than one tradable tick";return false;}
   slPrice=(side>0?powerFloorToTick(symbol,entryPrice-(double)distanceTicks*tickSize):
                    powerCeilToTick(symbol,entryPrice+(double)distanceTicks*tickSize));
   if(slPrice<=0.0||!MathIsValidNumber(slPrice)){detail="Could not align PIP stop to broker tick size";return false;}
   slDistance=MathAbs(entryPrice-slPrice);
   double tolerance=tickSize*0.01;
   if(slDistance<=0.0||slDistance>requestedDistance+tolerance){detail="Tick-aligned SL exceeds requested PIP distance";return false;}
   double minStop=(double)SymbolInfoInteger(symbol,SYMBOL_TRADE_STOPS_LEVEL)*point;
   bool valid=(side>0?slPrice<=tick.bid-minStop+tolerance:slPrice>=tick.ask+minStop-tolerance);
   if(!valid){
      detail="Requested PIP SL is inside broker minimum stop distance; entry blocked without widening SL. requested="+
         DoubleToString(requestedPips,2)+" PIP, broker minimum="+
         DoubleToString(minStop,(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS))+" price";
      slPrice=0.0;slDistance=0.0;return false;
   }
   detail="SL="+DoubleToString(requestedPips,2)+" PIP | pipSize="+DoubleToString(pipSize,8)+
      " | price distance="+DoubleToString(slDistance,(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS))+" | broker stop validated";
   return true;
}

// === BEGIN LOCKED POWERFULL ENTRY RULES: USER AUTHORIZATION REQUIRED FOR ANY CHANGE ===
void powerTryD1ExtremeEntry(int index,const MqlTick &tick,datetime barTime,
                             double candleOpen,double candleHigh,double candleLow,
                             double askHigh,double askLow,
                             bool hasPreviousTick,double previousBid,double previousAsk){
   if(index<0||index>=ArraySize(powerSymbols))return;
   string symbol=powerSymbols[index];

   // Independent replacement module switch. OFF disables only new entries;
   // existing POWERFULL positions continue through the normal manager.
   if(!EnablePowerfullExtremeOpenEntry){
      powerPublishState(index,"D1_EXTREME_OPEN_MODULE_OFF",
         "Open-to-extreme market-entry module is OFF; existing positions remain managed",barTime);
      return;
   }

   // LOCKED SAFETY: no new entries during the final 40 seconds of an M15 candle.
   // This is a pre-close blackout, not a warm-up after candle open.
   long tickSeconds=(long)(tick.time_msc/1000);
   long candleElapsed=(long)(tickSeconds-(long)barTime);
   if(barTime>0&&candleElapsed>=860&&candleElapsed<900){
      powerPublishState(index,"M15_FINAL_40S_NO_ENTRY",
         "New entries paused during the final 40 seconds of the current M15 candle; existing positions remain managed",barTime);
      return;
   }

   if(DemoOnly&&AccountInfoInteger(ACCOUNT_TRADE_MODE)!=ACCOUNT_TRADE_MODE_DEMO){
      powerPublishState(index,"BLOCKED_REAL_ACCOUNT",
         "D1 standalone is restricted to a demo account while DemoOnly=true",barTime);
      return;
   }

   double point=SymbolInfoDouble(symbol,SYMBOL_POINT);
   double ts=SymbolInfoDouble(symbol,SYMBOL_TRADE_TICK_SIZE);
   // Spread is informational only; it is never an entry filter or blocker.
   if(point<=0.0||ts<=0.0){
      powerPublishState(index,"D1_WAIT_DATA","Invalid MT5 point/tick geometry",barTime);
      return;
   }

   // H4 is the primary direction filter; H1 must confirm the same market structure.
   // Both use EA #190's exact confirmed-swing method: two closed candles on each side.
   int entryDirection=powerCachedConsensusStructure(index,symbol);
   int entryH4Structure=powerCachedH4Structure[index];
   int entryH1Structure=powerCachedH1Structure[index];
   int entryM15Direction=powerLiveCandleDirection(symbol,PERIOD_M15);
   if(entryDirection==0){
      powerPublishState(index,"M15_WAIT_H4_H1_STRUCTURE",
         "Entry blocked: H4 and H1 must both confirm the same HH+HL bullish or LH+LL bearish structure; H4="+
         IntegerToString(entryH4Structure)+" H1="+IntegerToString(entryH1Structure)+
         "; mixed, sideways or unconfirmed structure waits",barTime);
      return;
   }
   if(entryM15Direction==0){
      powerPublishState(index,"M15_WAIT_M15_COLOUR",
         "Entry trigger waits for a live M15 candle direction; BUY requires RED, SELL requires GREEN",barTime);
      return;
   }

   if(!MathIsValidNumber(PowerfullStopLossPips)||PowerfullStopLossPips<=0.0||
      !MathIsValidNumber(StandalonePipSize)||StandalonePipSize<=0.0){
      powerPublishState(index,"BLOCKED_SL_PIPS",
         "Set valid PowerfullStopLossPips and StandalonePipSize in MT5 Inputs; zero PIP disables new POWERFULL entries",barTime);
      return;
   }

   ENUM_ACCOUNT_MARGIN_MODE mm=(ENUM_ACCOUNT_MARGIN_MODE)AccountInfoInteger(ACCOUNT_MARGIN_MODE);
   if((mm!=ACCOUNT_MARGIN_MODE_RETAIL_HEDGING||AccountInfoInteger(ACCOUNT_HEDGE_ALLOWED)==0)&&
      powerCfg[index].maxLayers>1){
      powerPublishState(index,"BLOCKED_NETTING_ACCOUNT","D1 layers require hedging mode",barTime);
      return;
   }

   int total=0,buyN=0,sellN=0;
   double latestBuyLayerEntry=0.0,latestSellLayerEntry=0.0;
   long latestBuyLayerTime=-1,latestSellLayerTime=-1;
   for(int p=PositionsTotal()-1;p>=0;p--){
      ulong ticket=PositionGetTicket(p);
      if(ticket==0||PositionGetString(POSITION_SYMBOL)!=symbol||
         (long)PositionGetInteger(POSITION_MAGIC)!=POWERFULL_MAGIC)continue;
      total++;
      ENUM_POSITION_TYPE ps=(ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
      long openedMs=PositionGetInteger(POSITION_TIME_MSC);
      double openedPrice=PositionGetDouble(POSITION_PRICE_OPEN);
      if(ps==POSITION_TYPE_BUY){
         buyN++;
         if(openedMs>=latestBuyLayerTime){latestBuyLayerTime=openedMs;latestBuyLayerEntry=openedPrice;}
      }else if(ps==POSITION_TYPE_SELL){
         sellN++;
         if(openedMs>=latestSellLayerTime){latestSellLayerTime=openedMs;latestSellLayerEntry=openedPrice;}
      }
   }
   // A later layer must improve on the most recently filled same-side layer.
   // BUY improves only at a lower executable Ask; SELL improves only at a higher Bid.
   bool buyLayerPriceImproved=(buyN>0&&latestBuyLayerEntry>0.0&&tick.ask<latestBuyLayerEntry-ts*0.5);
   bool sellLayerPriceImproved=(sellN>0&&latestSellLayerEntry>0.0&&tick.bid>latestSellLayerEntry+ts*0.5);

   int cap=MathMax(1,MathMin(5,powerCfg[index].maxLayers));
   if(total>=cap){
      powerPublishState(index,"D1_LAYER_CAP",
         "Layer cap "+IntegerToString(total)+"/"+IntegerToString(cap),barTime);
      return;
   }
   if(buyN>0&&sellN>0){
      powerPublishState(index,"D1_MIXED_SIDE_GUARD",
         "Both directions already exist; no additional entries until the basket is resolved",barTime);
      return;
   }

   if(candleOpen<=0.0||candleHigh<candleLow||candleLow<=0.0){
      powerPublishState(index,"D1_CANDLE_DATA_INVALID",
         "Waiting for valid live M15 Open/High/Low data",barTime);
      return;
   }

   // POWERFULL M15 ENTRY:
   // Every layer requires a distinct live M15 extreme and a trailing weakening
   // confirmation from that newest candidate. No one-entry-per-candle restriction.
   // A later extreme replaces the candidate and restarts its weakening trail.
   int minExtremePoints=MathMax(1,PowerfullMinExtremeDistancePoints);
   double minExtremeDistance=minExtremePoints*point;
   if(powerEntryTrailBar[index]!=barTime){
      powerEntryTrailBar[index]=barTime;
      powerEntryTrailBuyLow[index]=0.0;
      powerEntryTrailSellHigh[index]=0.0;
      powerEntryTrailBuyArmed[index]=false;
      powerEntryTrailSellArmed[index]=false;
      powerEntryTrailBuyTVRelief[index]=0;
      powerEntryTrailSellTVRelief[index]=0;
   }
   bool buyNewExtreme=(powerMomentumLastBuyLow[index]<=0.0||
                       candleLow<powerMomentumLastBuyLow[index]-ts*0.5);
   bool sellNewExtreme=(powerMomentumLastSellHigh[index]<=0.0||
                        candleHigh>powerMomentumLastSellHigh[index]+ts*0.5);
   bool buyExtremeDistanceReached=(candleOpen-candleLow>=minExtremeDistance);
   bool sellExtremeDistanceReached=(candleHigh-candleOpen>=minExtremeDistance);
   // Layer 1 keeps the original 1,000-point M15 Open-to-extreme qualification.
   // Layer 2+ can continue across M15 candle changes while price remains adverse:
   // BUY must be below the latest BUY fill; SELL must be above the latest SELL fill.
   // Arm the candidate only at the live wick while the executable quote is better.
   bool buyLayerContinuationAtWick=(buyN>0&&buyLayerPriceImproved&&entryM15Direction<0&&
      candleLow<candleOpen&&tick.bid<=candleLow+ts*0.5);
   bool sellLayerContinuationAtWick=(sellN>0&&sellLayerPriceImproved&&entryM15Direction>0&&
      candleHigh>candleOpen&&tick.bid>=candleHigh-ts*0.5);
   if(((buyN==0&&buyNewExtreme&&buyExtremeDistanceReached)||buyLayerContinuationAtWick)&&candleLow<candleOpen){
      if(!powerEntryTrailBuyArmed[index]||candleLow<powerEntryTrailBuyLow[index]-ts*0.5){
         powerEntryTrailBuyLow[index]=candleLow;powerEntryTrailBuyArmed[index]=true;powerEntryTrailBuyTVRelief[index]=0;
      }
   }
   if(((sellN==0&&sellNewExtreme&&sellExtremeDistanceReached)||sellLayerContinuationAtWick)&&candleHigh>candleOpen){
      if(!powerEntryTrailSellArmed[index]||candleHigh>powerEntryTrailSellHigh[index]+ts*0.5){
         powerEntryTrailSellHigh[index]=candleHigh;powerEntryTrailSellArmed[index]=true;powerEntryTrailSellTVRelief[index]=0;
      }
   }
   int minWeakeningTicks=MathMax(1,PowerfullWeakeningMinTicks);
   int maxWeakeningTicks=MathMax(minWeakeningTicks,PowerfullWeakeningMaxTicks);
   double liveM15Range=MathMax(ts,candleHigh-candleLow);
   double weakeningPercent=MathMax(0.0,PowerfullWeakeningRangePercent);
   int adaptiveWeakeningTicks=(int)MathCeil((liveM15Range*(weakeningPercent/100.0))/ts);
   adaptiveWeakeningTicks=MathMax(minWeakeningTicks,MathMin(maxWeakeningTicks,adaptiveWeakeningTicks));

   // TICK VOLUME EXTREME IMPULSE (live M15 only):
   // Measure the current candle's tick-volume rate between successive live ticks.
   // No completed-candle averages, minimum-volume gate, or candle wait is used.
   long liveTickVolume=0;
   bool liveTickVolumeAvailable=false;
   MqlRates liveM15VolumeRates[];
   ArraySetAsSeries(liveM15VolumeRates,true);
   if(CopyRates(symbol,PERIOD_M15,0,1,liveM15VolumeRates)==1){
      liveTickVolume=liveM15VolumeRates[0].tick_volume;
      liveTickVolumeAvailable=true;
   }
   double liveTickRate=0.0;
   double priorLiveTickRate=powerD1LastTickRate[index];
   bool liveActivityChanged=false;
   if(powerD1VolumeBar[index]!=barTime){
      powerD1VolumeBar[index]=barTime;
      powerD1LastLiveVolume[index]=liveTickVolume;
      powerM15EntryLastTickMs[index]=tick.time_msc;
      powerD1LastTickRate[index]=0.0;
      priorLiveTickRate=0.0;
   }else if(liveTickVolumeAvailable&&powerM15EntryLastTickMs[index]>0&&
            tick.time_msc>powerM15EntryLastTickMs[index]){
      long volumeDelta=liveTickVolume-powerD1LastLiveVolume[index];
      long elapsedMs=tick.time_msc-powerM15EntryLastTickMs[index];
      if(volumeDelta>0&&elapsedMs>0){
         liveTickRate=1000.0*(double)volumeDelta/(double)elapsedMs;
         liveActivityChanged=(priorLiveTickRate<=0.0||
            MathAbs(liveTickRate-priorLiveTickRate)>=MathMax(0.01,priorLiveTickRate*0.10));
         powerD1LastTickRate[index]=liveTickRate;
      }
      powerD1LastLiveVolume[index]=liveTickVolume;
      powerM15EntryLastTickMs[index]=tick.time_msc;
   }
   string tickVolumeImpulseState=(liveTickRate>0.0?"LIVE_ACTIVITY":"NO_NEW_VOLUME_SAMPLE");
   // A counter-price response accompanied by a changing live tick-activity rate
   // shortens (never lengthens) the existing weakening trail by up to two ticks.
   // Thus Tick Volume can accelerate a qualified POWERFULL entry but cannot add a blocker.
   bool buyCounterVolumeResponse=(entryM15Direction<0&&entryDirection>0&&
      powerEntryTrailBuyArmed[index]&&hasPreviousTick&&tick.bid>previousBid+ts*0.1&&
      liveTickRate>0.0&&liveActivityChanged);
   bool sellCounterVolumeResponse=(entryM15Direction>0&&entryDirection<0&&
      powerEntryTrailSellArmed[index]&&hasPreviousTick&&tick.bid<previousBid-ts*0.1&&
      liveTickRate>0.0&&liveActivityChanged);
   if(buyCounterVolumeResponse){
      powerEntryTrailBuyTVRelief[index]=MathMax(powerEntryTrailBuyTVRelief[index],2);
      tickVolumeImpulseState="BUY_COUNTER_RESPONSE";
   }else if(sellCounterVolumeResponse){
      powerEntryTrailSellTVRelief[index]=MathMax(powerEntryTrailSellTVRelief[index],2);
      tickVolumeImpulseState="SELL_COUNTER_RESPONSE";
   }else if(liveTickRate>0.0){
      tickVolumeImpulseState="LIVE_IMPULSE_TRACKING";
   }
   // Keep the relief attached to the current extreme until a newer extreme or
   // the next M15 candle resets that candidate. It can only shorten the old trail.
   int activeTickVolumeRelief=0;
   if(entryM15Direction<0&&entryDirection>0&&powerEntryTrailBuyArmed[index]){
      activeTickVolumeRelief=powerEntryTrailBuyTVRelief[index];
      if(activeTickVolumeRelief>0&&tickVolumeImpulseState=="LIVE_IMPULSE_TRACKING")
         tickVolumeImpulseState="BUY_TV_RELIEF_ACTIVE";
   }else if(entryM15Direction>0&&entryDirection<0&&powerEntryTrailSellArmed[index]){
      activeTickVolumeRelief=powerEntryTrailSellTVRelief[index];
      if(activeTickVolumeRelief>0&&tickVolumeImpulseState=="LIVE_IMPULSE_TRACKING")
         tickVolumeImpulseState="SELL_TV_RELIEF_ACTIVE";
   }
   adaptiveWeakeningTicks=MathMax(minWeakeningTicks,adaptiveWeakeningTicks-activeTickVolumeRelief);
   double adaptiveWeakeningDistance=adaptiveWeakeningTicks*ts;
   bool buyWickWeakening=(powerEntryTrailBuyArmed[index]&&
      tick.bid>=powerEntryTrailBuyLow[index]+adaptiveWeakeningDistance);
   bool sellWickWeakening=(powerEntryTrailSellArmed[index]&&
      tick.bid<=powerEntryTrailSellHigh[index]-adaptiveWeakeningDistance);
   // The 1,000-point minimum qualifies the stored extreme candidate only.
   // Do not recheck distance from the executable quote after pullback: that would
   // invalidate the very weakening confirmation required for entry.
   // M15 execution: BUY = live M15 RED at its Low extreme; SELL = live M15 GREEN at its High extreme.
   // H4/H1 confirmed structure controls which direction is allowed.
   // Candidate must already have been armed by a distinct qualifying extreme.
   // Entry follows weakening from that stored high/low; a fresh extreme is NOT
   // required again on the execution tick.
   // Layer 1 retains the adaptive weakening trail. Layer 2+ enters on the
   // actual tick that extends the same-side M15 wick to a NEW extreme.
   // BUY touches the live Bid Low; SELL touches the live Bid High. Market
   // execution remains BUY at Ask / SELL at Bid, so spread/slippage still apply.
   bool buyLayerExtremeNow=(buyN>0&&buyLayerPriceImproved&&powerEntryTrailBuyArmed[index]&&
      tick.bid<=powerEntryTrailBuyLow[index]+ts*0.5);
   bool sellLayerExtremeNow=(sellN>0&&sellLayerPriceImproved&&powerEntryTrailSellArmed[index]&&
      tick.bid>=powerEntryTrailSellHigh[index]-ts*0.5);
   bool buyReady=(entryM15Direction<0&&entryDirection>0&&powerEntryTrailBuyArmed[index]&&
      (buyN>0?buyLayerExtremeNow:(buyWickWeakening&&(candleOpen-powerEntryTrailBuyLow[index]>=minExtremeDistance)))&&
      candleLow<candleOpen&&buyN<cap);
   bool sellReady=(entryM15Direction>0&&entryDirection<0&&powerEntryTrailSellArmed[index]&&
      (sellN>0?sellLayerExtremeNow:(sellWickWeakening&&(powerEntryTrailSellHigh[index]-candleOpen>=minExtremeDistance)))&&
      candleHigh>candleOpen&&sellN<cap);

   // Keep a single basket direction; never add an opposite-side hedge.
   if(buyN>0)sellReady=false;
   if(sellN>0)buyReady=false;
   if(!buyReady&&!sellReady){
      powerPublishState(index,"D1_OPEN_EXTREME_WAIT",
          "Waiting for a NEW live M15 extreme | BUY=M15 RED + H4/H1 bullish structure at Low | SELL=M15 GREEN + H4/H1 bearish structure at High"+
          " | layer 2+ requires better executable price than latest same-side fill (BUY lower Ask / SELL higher Bid), including across M15 candle changes"+
          " | layer 1 retains M15 1000-point Open-to-extreme activation and adaptive "+IntegerToString(adaptiveWeakeningTicks)+"-tick weakening trail; max five layers"+
          " | live M15 Tick Volume="+(liveTickVolumeAvailable?(string)liveTickVolume:"N/A")+
          " | TV impulse="+tickVolumeImpulseState+" rate="+DoubleToString(liveTickRate,2)+"/s"+
          " | layers="+IntegerToString(total)+"/"+IntegerToString(cap)+
         " | spread(info)="+DoubleToString((tick.ask-tick.bid)/ts,1)+" ticks",barTime);
      return;
   }

   int side=(buyReady?1:-1);
   double lot=powerCfg[index].lot;
   double minLot=SymbolInfoDouble(symbol,SYMBOL_VOLUME_MIN);
   double maxLot=SymbolInfoDouble(symbol,SYMBOL_VOLUME_MAX);
   double step=SymbolInfoDouble(symbol,SYMBOL_VOLUME_STEP);
   if(step<=0.0||lot<minLot-1e-8||lot>maxLot+1e-8){
      powerPublishState(index,"BLOCKED_LOT","Configured lot outside broker limits",barTime);
      return;
   }

   // Market execution at the current quote. For layer 2+, reject a quote
   // that would duplicate any existing same-side position's entry price.
   // The tolerance is half one tradable tick; a genuinely different tick price is allowed.
   double px=(side>0?tick.ask:tick.bid);
   if((side>0?buyN:sellN)>0){
      bool duplicateLayerPrice=false;
      double duplicateAgainst=0.0;
      for(int p=PositionsTotal()-1;p>=0;p--){
         ulong existingTicket=PositionGetTicket(p);
         if(existingTicket==0||PositionGetString(POSITION_SYMBOL)!=symbol||
            (long)PositionGetInteger(POSITION_MAGIC)!=POWERFULL_MAGIC)continue;
         ENUM_POSITION_TYPE existingSide=(ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
         if((side>0&&existingSide!=POSITION_TYPE_BUY)||(side<0&&existingSide!=POSITION_TYPE_SELL))continue;
         double existingEntry=PositionGetDouble(POSITION_PRICE_OPEN);
         if(MathAbs(existingEntry-px)<=ts*0.5){
            duplicateLayerPrice=true;
            duplicateAgainst=existingEntry;
            break;
         }
      }
      if(duplicateLayerPrice){
         powerPublishState(index,"D1_LAYER_PRICE_DUPLICATE",
            "Layer entry skipped: current market quote matches an existing same-side layer entry price; waiting for a distinct new extreme/price",barTime);
         Print("D1 LAYER DUPLICATE PRICE BLOCK symbol=",symbol,
            " side=",(side>0?"BUY":"SELL"),
            " quote=",DoubleToString(px,(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS)),
            " existing_entry=",DoubleToString(duplicateAgainst,(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS)),
            " extreme=",DoubleToString(side>0?powerEntryTrailBuyLow[index]:powerEntryTrailSellHigh[index],
               (int)SymbolInfoInteger(symbol,SYMBOL_DIGITS)));
         return;
      }
   }
   double sl=0.0,slDist=0.0;string slDetail="";
   if(!powerBuildPipStopLoss(symbol,side,px,tick,PowerfullStopLossPips,StandalonePipSize,
                             sl,slDist,slDetail)){
      powerPublishState(index,"BLOCKED_SL_PIPS",slDetail,barTime);
      Print("D1 OPEN-EXTREME SL BLOCK symbol=",symbol," side=",(side>0?"BUY":"SELL"),
            " requestedPips=",DoubleToString(PowerfullStopLossPips,2),
            " pipSize=",DoubleToString(StandalonePipSize,8)," reason=",slDetail);
      return;
   }

   ENUM_ORDER_TYPE marginOrderType=(side>0?ORDER_TYPE_BUY:ORDER_TYPE_SELL);
   long fillingModes=SymbolInfoInteger(symbol,SYMBOL_FILLING_MODE);
   long executionMode=SymbolInfoInteger(symbol,SYMBOL_TRADE_EXEMODE);
   ENUM_ORDER_TYPE_FILLING filling=ORDER_FILLING_RETURN;
   if((fillingModes&SYMBOL_FILLING_FOK)!=0)
      filling=ORDER_FILLING_FOK;
   else if((fillingModes&SYMBOL_FILLING_IOC)!=0)
      filling=ORDER_FILLING_IOC;
   else if(executionMode==SYMBOL_TRADE_EXECUTION_MARKET){
      powerPublishState(index,"BLOCKED_FILLING_MODE",
         "No supported FOK/IOC filling mode for Market Execution",barTime);
      return;
   }

   MqlTradeRequest marginRequest={};
   MqlTradeCheckResult marginCheck={};
   marginRequest.action=TRADE_ACTION_DEAL;
   marginRequest.magic=POWERFULL_MAGIC;
   marginRequest.symbol=symbol;
   marginRequest.volume=lot;
   marginRequest.type=marginOrderType;
   marginRequest.price=px;
   marginRequest.sl=sl;
   marginRequest.deviation=(ulong)powerCfg[index].deviationPoints;
   marginRequest.type_filling=filling;
   marginRequest.type_time=ORDER_TIME_GTC;
   marginRequest.comment=(side>0?"D1-OPEN-LOW-BUY":"D1-OPEN-HIGH-SELL");

   ResetLastError();
   bool marginCheckOk=OrderCheck(marginRequest,marginCheck);
   int marginCheckError=GetLastError();
   if(!marginCheckOk||!MathIsValidNumber(marginCheck.margin_free)||marginCheck.margin_free<0.0){
      powerPublishState(index,"BLOCKED_INSUFFICIENT_MARGIN",
         "MT5 OrderCheck rejected the proposed deal or projected free margin is negative",barTime);
      Print("D1 ORDER CHECK FAILED symbol=",symbol," side=",(side>0?"BUY":"SELL"),
            " lot=",DoubleToString(lot,2),
            " price=",DoubleToString(px,(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS)),
            " check_ok=",(marginCheckOk?"true":"false"),
            " retcode=",marginCheck.retcode,
            " required_margin=",DoubleToString(marginCheck.margin,2),
            " projected_free_margin=",DoubleToString(marginCheck.margin_free,2),
            " projected_equity=",DoubleToString(marginCheck.equity,2),
            " margin_level=",DoubleToString(marginCheck.margin_level,2),
            " comment=",marginCheck.comment," err=",marginCheckError);
      return;
   }

   powerTrade.SetExpertMagicNumber(POWERFULL_MAGIC);
   powerTrade.SetDeviationInPoints(powerCfg[index].deviationPoints);
   powerTrade.SetTypeFillingBySymbol(symbol);
   powerTrade.SetAsyncMode(false);
   ResetLastError();
   bool sent=(side>0?
      powerTrade.Buy(lot,symbol,0.0,sl,0.0,"D1-OPEN-LOW-BUY"):
      powerTrade.Sell(lot,symbol,0.0,sl,0.0,"D1-OPEN-HIGH-SELL"));
   uint rc=powerTrade.ResultRetcode();

   if(sent&&(rc==TRADE_RETCODE_DONE||rc==TRADE_RETCODE_PLACED||
             rc==TRADE_RETCODE_DONE_PARTIAL)){
      // Verify broker-side SL on the newly opened POWERFULL position.
      ulong verifiedTicket=0;
      long newestPositionMs=-1;
      double actualSL=0.0;
      for(int p=PositionsTotal()-1;p>=0;p--){
         ulong pt=PositionGetTicket(p);
         if(pt==0||!PositionSelectByTicket(pt))continue;
         if(PositionGetString(POSITION_SYMBOL)!=symbol||
            (long)PositionGetInteger(POSITION_MAGIC)!=POWERFULL_MAGIC)continue;
         ENUM_POSITION_TYPE pside=(ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
         if((side>0&&pside!=POSITION_TYPE_BUY)||(side<0&&pside!=POSITION_TYPE_SELL))continue;
         long openedMs=PositionGetInteger(POSITION_TIME_MSC);
         if(openedMs>=newestPositionMs){
            newestPositionMs=openedMs;
            verifiedTicket=pt;
            actualSL=PositionGetDouble(POSITION_SL);
         }
      }
      if(verifiedTicket>0&&(actualSL<=0.0||MathAbs(actualSL-sl)>ts*0.5)){
         ResetLastError();
         bool modified=powerTrade.PositionModify(verifiedTicket,sl,0.0);
         uint modifyRc=powerTrade.ResultRetcode();
         if(PositionSelectByTicket(verifiedTicket))actualSL=PositionGetDouble(POSITION_SL);
         Print("D1 SL VERIFY symbol=",symbol," ticket=",verifiedTicket,
            " modify=",modified," retcode=",modifyRc,
            " requestedSL=",DoubleToString(sl,(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS)),
            " actualSL=",DoubleToString(actualSL,(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS)),
            " status=",(actualSL>0.0&&MathAbs(actualSL-sl)<=ts*0.5?"VERIFIED":"CHECK_REQUIRED"),
            " err=",GetLastError());
      }else if(verifiedTicket==0){
         Print("D1 SL VERIFY PENDING symbol=",symbol," side=",(side>0?"BUY":"SELL"),
               " deal=",powerTrade.ResultDeal()," requestedSL=",
               DoubleToString(sl,(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS)));
      }

       // Consume this same-side wick extreme only after a successful broker fill.
       // A failed request may retry. Layer 2+ may re-arm on a later M15 candle
       // only when the executable quote improves on the latest same-side fill.
       if(side>0){
          powerMomentumLastBuyLow[index]=powerEntryTrailBuyLow[index];
          powerEntryTrailBuyArmed[index]=false;
          powerEntryTrailBuyLow[index]=0.0;
          powerEntryTrailBuyTVRelief[index]=0;
       }else{
          powerMomentumLastSellHigh[index]=powerEntryTrailSellHigh[index];
          powerEntryTrailSellArmed[index]=false;
          powerEntryTrailSellHigh[index]=0.0;
          powerEntryTrailSellTVRelief[index]=0;
       }
      Print("D1 OPEN-EXTREME ENTRY OK ",symbol,
            " side=",(side>0?"BUY_AT_LIVE_M15_LOW":"SELL_AT_LIVE_M15_HIGH"),
            " layer=",total+1,"/",cap,
            " open=",DoubleToString(candleOpen,(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS)),
            " extreme=",DoubleToString(side>0?candleLow:candleHigh,(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS)),
            " execution=",DoubleToString(px,(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS)),
            " M15=",entryM15Direction>0?"GREEN":"RED",
            " H4_structure=",entryH4Structure," H1_structure=",entryH1Structure,
            " SL_PIPS=",DoubleToString(PowerfullStopLossPips,2),
            " SL_price=",DoubleToString(sl,(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS)),
            " TV_rate=",DoubleToString(liveTickRate,2),
            " TV_impulse=",tickVolumeImpulseState,
            " TV_relief_ticks=",activeTickVolumeRelief,
            " weakening_ticks=",adaptiveWeakeningTicks,
            " layer_entry_mode=",((side>0?buyN:sellN)>0?"BETTER_PRICE_CROSS_CANDLE":"FIRST_LAYER_WEAKENING"),
            " latest_layer_entry=",DoubleToString((side>0?latestBuyLayerEntry:latestSellLayerEntry),(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS)),
            " retcode=",rc);
      powerPublishState(index,"D1_OPEN_EXTREME_ENTRY_SENT",
         string(side>0?"BUY immediately at a new M15 Low below Open":"SELL immediately at a new M15 High above Open")+
         " | layer="+IntegerToString(total+1)+"/"+IntegerToString(cap)+
         " | M15 colour="+(entryM15Direction>0?"GREEN":"RED")+
         " | H4 structure="+IntegerToString(entryH4Structure)+
         " | H1 structure="+IntegerToString(entryH1Structure)+
         " | adaptive wick weakening="+IntegerToString(adaptiveWeakeningTicks)+" ticks; same-candle layers allowed",barTime);
   }else{
      Print("D1 OPEN-EXTREME ENTRY FAILED ",symbol,
            " side=",(side>0?"BUY_AT_LIVE_M15_LOW":"SELL_AT_LIVE_M15_HIGH"),
            " retcode=",rc," desc=",powerTrade.ResultRetcodeDescription());
      powerPublishState(index,"D1_OPEN_EXTREME_ENTRY_FAILED",
         powerTrade.ResultRetcodeDescription(),barTime);
   }
}


void powerClosedDealStats(string symbol,int &wins,int &losses,int &closed){
   int idx=-1;for(int k=0;k<ArraySize(powerSymbols);k++)if(powerSymbols[k]==symbol){idx=k;break;}
   if(idx>=0&&powerStatsCalcMs[idx]>0&&(uint)(GetTickCount()-powerStatsCalcMs[idx])<30000){
      wins=powerStatsWins[idx];losses=powerStatsLosses[idx];closed=powerStatsClosed[idx];return;
   }
   wins=0;losses=0;closed=0;
   datetime to=TimeCurrent(),from=to-30*86400;
   if(!HistorySelect(from,to))return;
   ulong positionIds[];double positionNet[];bool positionHasExit[],positionStillOpen[];
   for(int i=0;i<HistoryDealsTotal();i++){
      ulong deal=HistoryDealGetTicket(i);if(deal==0)continue;
      if(HistoryDealGetString(deal,DEAL_SYMBOL)!=symbol)continue;
      ulong pid=(ulong)HistoryDealGetInteger(deal,DEAL_POSITION_ID);
      string sessionKey="PW_SID_"+(string)pid;
      bool tracked=GlobalVariableCheck(sessionKey);
      long dealMagic=(long)HistoryDealGetInteger(deal,DEAL_MAGIC);
      if(dealMagic!=POWERFULL_MAGIC&&!tracked)continue;
      int pidx=-1;for(int p=0;p<ArraySize(positionIds);p++)if(positionIds[p]==pid){pidx=p;break;}
      if(pidx<0){pidx=ArraySize(positionIds);ArrayResize(positionIds,pidx+1);ArrayResize(positionNet,pidx+1);
         ArrayResize(positionHasExit,pidx+1);ArrayResize(positionStillOpen,pidx+1);
         positionIds[pidx]=pid;positionNet[pidx]=0.0;positionHasExit[pidx]=false;positionStillOpen[pidx]=false;}
      positionNet[pidx]+=HistoryDealGetDouble(deal,DEAL_PROFIT)+HistoryDealGetDouble(deal,DEAL_SWAP)+
                         HistoryDealGetDouble(deal,DEAL_COMMISSION)+HistoryDealGetDouble(deal,DEAL_FEE);
      ENUM_DEAL_ENTRY entry=(ENUM_DEAL_ENTRY)HistoryDealGetInteger(deal,DEAL_ENTRY);
      if(entry==DEAL_ENTRY_OUT||entry==DEAL_ENTRY_OUT_BY||entry==DEAL_ENTRY_INOUT)
         positionHasExit[pidx]=true;
   }
   for(int p=PositionsTotal()-1;p>=0;p--){ulong ticket=PositionGetTicket(p);
      if(ticket==0||!PositionSelectByTicket(ticket)||(long)PositionGetInteger(POSITION_MAGIC)!=POWERFULL_MAGIC||
         PositionGetString(POSITION_SYMBOL)!=symbol)continue;
      ulong pid=(ulong)PositionGetInteger(POSITION_IDENTIFIER);
      for(int q=0;q<ArraySize(positionIds);q++)if(positionIds[q]==pid){positionStillOpen[q]=true;break;}}
   for(int q=0;q<ArraySize(positionIds);q++){if(!positionHasExit[q]||positionStillOpen[q])continue;
      if(positionNet[q]>0.0)wins++;else if(positionNet[q]<0.0)losses++;}
   closed=wins+losses;
   if(idx>=0){powerStatsWins[idx]=wins;powerStatsLosses[idx]=losses;powerStatsClosed[idx]=closed;
      powerStatsCalcMs[idx]=GetTickCount();}
}

double powerProjectedNet(ulong ticket){
   if(ticket==0||!PositionSelectByTicket(ticket))return 0.0;
   double realizedProfit=0.0,realizedSwap=0.0,incurredCosts=0.0;
   double entryVolume=0.0,entryChargeEstimate=0.0;
   ulong positionId=(ulong)PositionGetInteger(POSITION_IDENTIFIER);
   double remainingVolume=PositionGetDouble(POSITION_VOLUME);
   bool historyReady=(positionId>0&&HistorySelectByPosition(positionId));
   string warnKey="PW_NET_HISTORY_WARN_"+IntegerToString((long)ticket);
   if(!historyReady){
      uint nowMs=GetTickCount();
      if(!GlobalVariableCheck(warnKey)||(uint)(nowMs-(uint)GlobalVariableGet(warnKey))>=30000){
         Print("POWERFULL NET WAIT symbol=",PositionGetString(POSITION_SYMBOL),
            " ticket=",ticket," position_id=",positionId,
            " reason=POSITION_HISTORY_NOT_READY",
            " action=do_not_treat_floating_profit_as_positive_net");
         GlobalVariableSet(warnKey,(double)nowMs);
      }
      return 0.0; // Fail closed until entry charges and earlier partial deals are readable.
   }
   for(int i=0;i<HistoryDealsTotal();i++){
      ulong deal=HistoryDealGetTicket(i);if(deal==0)continue;
      realizedProfit+=HistoryDealGetDouble(deal,DEAL_PROFIT);
      realizedSwap+=HistoryDealGetDouble(deal,DEAL_SWAP);
      double commission=HistoryDealGetDouble(deal,DEAL_COMMISSION),fee=HistoryDealGetDouble(deal,DEAL_FEE);
      incurredCosts+=commission+fee;
      long entry=HistoryDealGetInteger(deal,DEAL_ENTRY);
      if(entry==DEAL_ENTRY_IN||entry==DEAL_ENTRY_INOUT){
         entryVolume+=HistoryDealGetDouble(deal,DEAL_VOLUME);
         entryChargeEstimate+=MathAbs(commission)+MathAbs(fee);
      }
   }
   if(entryVolume<=0.0){
      uint nowMs=GetTickCount();
      if(!GlobalVariableCheck(warnKey)||(uint)(nowMs-(uint)GlobalVariableGet(warnKey))>=30000){
         Print("POWERFULL NET WAIT symbol=",PositionGetString(POSITION_SYMBOL),
            " ticket=",ticket," position_id=",positionId,
            " reason=POSITION_ENTRY_DEAL_NOT_FOUND",
            " action=do_not_treat_floating_profit_as_positive_net");
         GlobalVariableSet(warnKey,(double)nowMs);
      }
      return 0.0;
   }
   if(GlobalVariableCheck(warnKey))GlobalVariableDel(warnKey);
   double estimatedExitCosts=(entryChargeEstimate/entryVolume)*remainingVolume;
   return realizedProfit+PositionGetDouble(POSITION_PROFIT)+realizedSwap+
          PositionGetDouble(POSITION_SWAP)+incurredCosts-estimatedExitCosts;
}

bool powerClosePosition(ulong ticket,string reason){
   if(ticket==0||!PositionSelectByTicket(ticket))return false;
   string symbol=PositionGetString(POSITION_SYMBOL);
   ENUM_POSITION_TYPE closeSide=(ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
   double closeVolume=PositionGetDouble(POSITION_VOLUME);
   double closeEntry=PositionGetDouble(POSITION_PRICE_OPEN);
   double closeSL=PositionGetDouble(POSITION_SL);
   double closeNet=powerProjectedNet(ticket);
   powerExpertLog("CLOSE_REQUEST","ticket="+(string)ticket+" symbol="+symbol+
      " side="+(closeSide==POSITION_TYPE_BUY?"BUY":"SELL")+" reason="+reason+
      " volume="+DoubleToString(closeVolume,2)+" entry="+DoubleToString(closeEntry,(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS))+
      " SL="+DoubleToString(closeSL,(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS))+
      " projected_net="+DoubleToString(closeNet,2));
   powerTrade.SetExpertMagicNumber(POWERFULL_MAGIC);powerTrade.SetTypeFillingBySymbol(symbol);
   ResetLastError();bool ok=powerTrade.PositionClose(ticket);uint rc=powerTrade.ResultRetcode();
   if(ok&&(rc==TRADE_RETCODE_DONE||rc==TRADE_RETCODE_DONE_PARTIAL)){
      bool remains=PositionSelectByTicket(ticket);
      double remainingVolume=(remains?PositionGetDouble(POSITION_VOLUME):0.0);
      Print("POWERFULL CLOSE ",(remains?"PARTIAL":"COMPLETE")," symbol=",symbol,
         " ticket=",ticket," reason=",reason," retcode=",rc," remaining_volume=",DoubleToString(remainingVolume,8));
      // Retain per-ticket peak and mode state if the broker filled only part of the close.
      if(!remains||remainingVolume<=0.0){
         string suffix=IntegerToString((long)ticket);
         string keys[33]={"PW_HMODE_","PW_HBAR_","PW_PEAK_","PW_PEAK_NET_","PW_LR_WAS_NEG_",
            "PW_LR_PEAK_NET_","PW_RISK_ARM_","PW_RISK_ADVERSE_","PW_RISK_RECOVERY_",
            "PW_RISK_LASTPX_","PW_RISK_REC_TICKS_","PW_A5_ARM_","PW_A5_ADVERSE_COUNT_",
            "PW_A5_LAST_BAR_","PW_A5_COOLDOWN_","PW_LR_ADVERSE_TICKS_","PW_LR_LOG_MS_","PW_NET_LIVE_","PW_NET_HISTORY_WARN_",
            "PW_LR_PHASE_","PW_LR_ADVERSE_","PW_LR_RB1_","PW_LR_PULLBACK_","PW_LR_RB2_","PW_LR_ADVERSE_BREAK_","PW_LR_M15_EXTREME_CLOSE_",
            "PW_PROFIT_FLOOR_","PW_TP_ACTIVE_","PW_TP1_PEAK_PRICE_","PW_TP2_PRICE_","PW_TP2_FROZEN_","PW_TP_ACTIVATION_PRICE_","PW_TP2_FROZEN_FLAG_"};
         for(int k=0;k<ArraySize(keys);k++){string key=keys[k]+suffix;if(GlobalVariableCheck(key))GlobalVariableDel(key);}
      }else Print("POWERFULL CLOSE RESIDUAL POSITION symbol=",symbol," ticket=",ticket,
         " remaining_volume=",DoubleToString(remainingVolume,8)," action=keep_peak_and_rescue_state");
      return true;
   }
   powerExpertLog("CLOSE_FAILED","ticket="+(string)ticket+" symbol="+symbol+" reason="+reason+
      " retcode="+(string)rc+" description="+powerTrade.ResultRetcodeDescription()+" error="+(string)GetLastError());
   Print("POWERFULL CLOSE FAILED symbol=",symbol," ticket=",ticket," reason=",reason,
      " retcode=",rc," desc=",powerTrade.ResultRetcodeDescription()," err=",GetLastError());
   return false;
}

bool powerWeekendCloseDue(){
   if(!PowerfullCloseBeforeWeekend)return false;
   datetime serverNow=TimeTradeServer();
   if(serverNow<=0)serverNow=TimeCurrent();
   if(serverNow<=0)return false;
   MqlDateTime st; TimeToStruct(serverNow,st);
   if(st.day_of_week!=5)return false;
   int hh=MathMax(0,MathMin(23,PowerfullFridayCloseHour));
   int mm=MathMax(0,MathMin(59,PowerfullFridayCloseMinute));
   return (st.hour>hh||(st.hour==hh&&st.min>=mm));
}
void powerApplyWeekendClose(string symbol){
   powerCancelPendingForSymbol(symbol);
   for(int i=PositionsTotal()-1;i>=0;i--){
      ulong ticket=PositionGetTicket(i);
      if(ticket==0||PositionGetString(POSITION_SYMBOL)!=symbol||
         (long)PositionGetInteger(POSITION_MAGIC)!=POWERFULL_MAGIC)continue;
      powerClosePosition(ticket,"WEEKEND_FLAT_FRIDAY");
   }
}
bool powerA6StructureBreak(string symbol,ENUM_TIMEFRAMES tf,bool isBuy,int lookback){
   MqlRates rates[]; ArraySetAsSeries(rates,true);
   int need=lookback+1;
   if(CopyRates(symbol,tf,1,need,rates)<need)return false;
   double lastClose=rates[0].close;
   if(lastClose<=0.0)return false;
   double boundary=(isBuy?DBL_MAX:-DBL_MAX);
   for(int i=1;i<need;i++){
      if(rates[i].high<=0.0||rates[i].low<=0.0)return false;
      if(isBuy)boundary=MathMin(boundary,rates[i].low);
      else boundary=MathMax(boundary,rates[i].high);
   }
   return (isBuy?lastClose<boundary:lastClose>boundary);
}
bool powerManageLossRescue(int index,const MqlTick &tick,bool hasPreviousTick,double previousBid,double previousAsk){
   if(index<0||index>=ArraySize(powerSymbols))return false;
   string symbol=powerSymbols[index];
   double tickSize=SymbolInfoDouble(symbol,SYMBOL_TRADE_TICK_SIZE);
   if(tickSize<=0.0)return false;
   int m5Structure=powerConfirmedSwingStructure(symbol,PERIOD_M5);
   bool closedAny=false;
   int closedCount=0;
   uint nowMs=GetTickCount();
   for(int i=PositionsTotal()-1;i>=0;i--){
      ulong ticket=PositionGetTicket(i);
      if(ticket==0||!PositionSelectByTicket(ticket)||
         PositionGetString(POSITION_SYMBOL)!=symbol||
         (long)PositionGetInteger(POSITION_MAGIC)!=POWERFULL_MAGIC)continue;
      string suffix=IntegerToString((long)ticket);
      string modeKey="PW_HMODE_"+suffix;
      if(!GlobalVariableCheck(modeKey)||(int)GlobalVariableGet(modeKey)!=POWERFULL_MODE_LOSS_RESCUE)continue;
      // M15 extreme trigger may close this position only when projected net is positive.
      // If net is not positive yet, clear the one-tick request and continue normal rescue management.
      string m15EmergencyCloseKey="PW_LR_M15_EXTREME_CLOSE_"+suffix;
      if(GlobalVariableCheck(m15EmergencyCloseKey)){
         double m15ExtremeProjectedNet=powerProjectedNet(ticket);
         if(m15ExtremeProjectedNet>0.0){
            Print("POWERFULL LOSS_RESCUE M15 EXTREME POSITIVE CLOSE symbol=",symbol,
               " ticket=",ticket," projected_net=",DoubleToString(m15ExtremeProjectedNet,2),
               " action=CLOSE_MARKET_ONLY_POSITIVE_NET");
            if(powerClosePosition(ticket,"LOSS_RESCUE_M15_LIVE_EXTREME_7000_POINTS")){
               closedAny=true;closedCount++;continue;
            }
         }else{
            Print("POWERFULL LOSS_RESCUE M15 EXTREME WAIT_POSITIVE symbol=",symbol,
               " ticket=",ticket," projected_net=",DoubleToString(m15ExtremeProjectedNet,2),
               " action=KEEP_POSITION_AND_CONTINUE_RESCUE");
            GlobalVariableDel(m15EmergencyCloseKey);
         }
      }

      bool isBuy=((ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE)==POSITION_TYPE_BUY);
      int side=(isBuy?1:-1);
      double executable=(isBuy?tick.bid:tick.ask);
      double entry=PositionGetDouble(POSITION_PRICE_OPEN);
      bool m5Break=powerA6StructureBreak(symbol,PERIOD_M5,isBuy,12);
      int m15Structure=powerConfirmedSwingStructure(symbol,PERIOD_M15);
      bool m15Break=powerA6StructureBreak(symbol,PERIOD_M15,isBuy,8);
      // Additional emergency/activation paths read H1 and H4 independently.
      int h1Structure=powerConfirmedSwingStructure(symbol,PERIOD_H1);
      int h4Structure=powerConfirmedSwingStructure(symbol,PERIOD_H4);
      // Preserve the original Early Exit confirmation exactly as it was.
      bool rescueTrendStillAgainst=((m15Structure==-side||m15Break)&&m5Break);
      // "Not supporting" includes an opposing or neutral confirmed structure.
      bool m5NotSupporting=(m5Structure!=side||m5Break);
      bool m15NotSupporting=(m15Structure!=side||m15Break);
      bool h1NotSupporting=(h1Structure!=side);
      bool h4NotSupporting=(h4Structure!=side);

      // Recovery gate: price must be outside the peak-to-entry/open zone,
      // projected net must be positive, and both closed M5 and M15 structures
      // must confirm the original position direction.
      string peakPriceKey="PW_PEAK_"+suffix;
      double peakPrice=(GlobalVariableCheck(peakPriceKey)?GlobalVariableGet(peakPriceKey):entry);
      double recoveryTolerance=tickSize*0.1;
      // Include the exact Open Entry boundary in the peak-to-entry rescue zone.
      bool recoveryLossZone=(isBuy?
         (executable<peakPrice-recoveryTolerance&&executable>=entry):
         (executable>peakPrice+recoveryTolerance&&executable<=entry));
      bool outsideRecoveryLossZone=!recoveryLossZone;
      double rescueNet=powerProjectedNet(ticket);
      int recoveryM5=powerConfirmedSwingStructure(symbol,PERIOD_M5);
      int recoveryM15=powerConfirmedSwingStructure(symbol,PERIOD_M15);
      string wasNegativeKey="PW_LR_WAS_NEG_"+suffix;
      if(rescueNet<=0.0&&!GlobalVariableCheck(wasNegativeKey))
         GlobalVariableSet(wasNegativeKey,1.0);

      string rescuePeakNetKey="PW_PEAK_NET_"+suffix;
      double rescuePeakNet=(GlobalVariableCheck(rescuePeakNetKey)?
         GlobalVariableGet(rescuePeakNetKey):MathMax(0.0,rescueNet));

      // LOSS_RESCUE owns every layer until its own net profit reaches +$3
      // and H4/H1/M15 confirmed structures all support the open direction.
      // The activation price is solved per ticket with OrderCalcProfit, so lot
      // size and broker contract specifications are handled automatically.
      double activationPrice=0.0;
      bool activationPriceReady=powerPriceForNetTarget(ticket,3.0,activationPrice);
      bool activationPriceReached=(activationPriceReady&&
         (isBuy?tick.bid>=activationPrice:tick.ask<=activationPrice));
      bool activationStructureAligned=(recoveryM15==side&&h1Structure==side&&h4Structure==side);
      if(rescueNet>=3.0&&rescuePeakNet>=3.0&&activationPriceReached&&activationStructureAligned){
         GlobalVariableSet("PW_TP_ACTIVE_"+suffix,1.0);
         GlobalVariableSet("PW_TP1_PEAK_PRICE_"+suffix,executable);
         GlobalVariableSet("PW_TP_ACTIVATION_PRICE_"+suffix,activationPrice);
         GlobalVariableSet("PW_TP2_PRICE_"+suffix,
            executable+(isBuy?1.0:-1.0)*POWERFULL_TP2_TRAIL_PRICE_DISTANCE);
         GlobalVariableSet(modeKey,(double)POWERFULL_MODE_TREND_HOLD);
         string activationKeys[7]={"PW_LR_PHASE_","PW_LR_ADVERSE_","PW_LR_RB1_",
            "PW_LR_PULLBACK_","PW_LR_RB2_","PW_LR_ADVERSE_BREAK_","PW_LR_WAS_NEG_"};
         for(int k=0;k<ArraySize(activationKeys);k++){
            string activationKey=activationKeys[k]+suffix;
            if(GlobalVariableCheck(activationKey))GlobalVariableDel(activationKey);
         }
         Print("POWERFULL TP1 TP2 ACTIVATED symbol=",symbol," ticket=",ticket,
            " side=",(isBuy?"BUY":"SELL")," volume=",DoubleToString(PositionGetDouble(POSITION_VOLUME),2),
            " net_profit=",DoubleToString(rescueNet,2)," activation_net=3.00",
            " activation_price=",DoubleToString(activationPrice,(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS)),
            " m15_structure=",recoveryM15," h1_structure=",h1Structure," h4_structure=",h4Structure,
            " action=ENABLE_DYNAMIC_TP1_35PCT_TP2_1_5_PIP");
         continue;
      }

      // No recovery path may bypass the +$3 per-layer and H4/H1/M15 gate.
      // LOSS_RESCUE remains responsible until that exact activation condition is met.

      string phaseKey="PW_LR_PHASE_"+suffix;
      string adverseKey="PW_LR_ADVERSE_"+suffix;
      string rebound1Key="PW_LR_RB1_"+suffix;
      string pullbackKey="PW_LR_PULLBACK_"+suffix;
      string rebound2Key="PW_LR_RB2_"+suffix;
      string adverseBreakKey="PW_LR_ADVERSE_BREAK_"+suffix;
      int phase=(GlobalVariableCheck(phaseKey)?(int)GlobalVariableGet(phaseKey):0);
      double adverseExtreme=(GlobalVariableCheck(adverseKey)?GlobalVariableGet(adverseKey):executable);
      double rebound1=(GlobalVariableCheck(rebound1Key)?GlobalVariableGet(rebound1Key):0.0);
      double pullback=(GlobalVariableCheck(pullbackKey)?GlobalVariableGet(pullbackKey):0.0);
      double rebound2=(GlobalVariableCheck(rebound2Key)?GlobalVariableGet(rebound2Key):0.0);

      // A negative-net rescue may close early only when M5 and M15 confirm
      // structural failure. A failed second rebound alone is not a loss-close.
      // Broker SL and the hard-loss guard remain the final loss protections.
      bool newAdverse=(isBuy?executable<adverseExtreme-tickSize:executable>adverseExtreme+tickSize);
      if(newAdverse){
         adverseExtreme=executable;
         GlobalVariableSet(adverseKey,adverseExtreme);
         GlobalVariableSet(adverseBreakKey,1.0);
      }
      bool adverseExtensionPending=(GlobalVariableCheck(adverseBreakKey)&&GlobalVariableGet(adverseBreakKey)>=0.5);
      if(adverseExtensionPending&&rescueNet>0.0&&rescueTrendStillAgainst){
         Print("POWERFULL LOSS_RESCUE EARLY EXIT symbol=",symbol," ticket=",ticket,
            " new_adverse_extreme=",DoubleToString(adverseExtreme,(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS)),
            " m5_break=true m15_structure=",m15Structure,
            " projected_net=",DoubleToString(rescueNet,2),
            " action=CLOSE_CONFIRMED_MTF_FAILURE");
         if(powerClosePosition(ticket,"LOSS_RESCUE_CONFIRMED_MTF_FAILURE")){
            closedAny=true;closedCount++;continue;
         }
      }

      // LOSS_RESCUE remains armed until positive-net M5+M15 recovery, a
      // confirmed multi-timeframe failure, Profit Lock, or broker SL protection.

      // Per-ticket two-rebound sequence: adverse extreme -> rebound 1 ->
      // pullback boundary -> rebound 2. No fixed USD or percentage target.
      if(phase==0){
         if(isBuy?executable>=adverseExtreme+tickSize*2.0:executable<=adverseExtreme-tickSize*2.0){
            rebound1=executable;phase=1;
            GlobalVariableSet(rebound1Key,rebound1);
            GlobalVariableSet(phaseKey,(double)phase);
         }
      }else if(phase==1){
         if(isBuy&&executable>rebound1){rebound1=executable;GlobalVariableSet(rebound1Key,rebound1);}
         if(!isBuy&&executable<rebound1){rebound1=executable;GlobalVariableSet(rebound1Key,rebound1);}
         if(isBuy?executable<=rebound1-tickSize*2.0:executable>=rebound1+tickSize*2.0){
            pullback=executable;phase=2;
            GlobalVariableSet(pullbackKey,pullback);
            GlobalVariableSet(phaseKey,(double)phase);
         }
      }else if(phase==2){
         if(isBuy&&executable<pullback){pullback=executable;GlobalVariableSet(pullbackKey,pullback);}
         if(!isBuy&&executable>pullback){pullback=executable;GlobalVariableSet(pullbackKey,pullback);}
         if(isBuy?executable>=pullback+tickSize*2.0:executable<=pullback-tickSize*2.0){
            rebound2=executable;phase=3;
            GlobalVariableSet(rebound2Key,rebound2);
            GlobalVariableSet(phaseKey,(double)phase);
         }
      }else if(phase==3){
         if(isBuy&&executable>rebound2){rebound2=executable;GlobalVariableSet(rebound2Key,rebound2);}
         if(!isBuy&&executable<rebound2){rebound2=executable;GlobalVariableSet(rebound2Key,rebound2);}
         bool failedSecondRebound=(isBuy?executable<pullback-tickSize:executable>pullback+tickSize);
         if(failedSecondRebound&&rescueNet>0.0){
            Print("POWERFULL LOSS_RESCUE SECOND REBOUND FAILED symbol=",symbol," ticket=",ticket,
               " rebound1=",DoubleToString(rebound1,(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS)),
               " pullback_boundary=",DoubleToString(pullback,(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS)),
               " rebound2_peak=",DoubleToString(rebound2,(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS)),
               " action=CLOSE_ON_PULLBACK_BREAK_POSITIVE_NET_ONLY");
            if(powerClosePosition(ticket,"LOSS_RESCUE_SECOND_REBOUND_FAILED_POSITIVE_NET")){
               closedAny=true;closedCount++;continue;
            }
         }
      }

      string logKey="PW_LR_LOG_MS_"+suffix;
      bool logDue=(!GlobalVariableCheck(logKey)||
                   (uint)(nowMs-(uint)GlobalVariableGet(logKey))>=1000);
      if(logDue){
         double net=powerProjectedNet(ticket);
         double peakNet=(GlobalVariableCheck("PW_PEAK_NET_"+suffix)?GlobalVariableGet("PW_PEAK_NET_"+suffix):MathMax(0.0,net));
         Print("POWERFULL LOSS_RESCUE STRUCTURE symbol=",symbol," ticket=",ticket,
            " phase=",phase," adverse=",DoubleToString(adverseExtreme,(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS)),
            " rebound1=",DoubleToString(rebound1,(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS)),
            " pullback=",DoubleToString(pullback,(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS)),
            " rebound2=",DoubleToString(rebound2,(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS)),
            " m5_structure=",m5Structure," m5_break=",m5Break,
            " entry_open=",DoubleToString(entry,(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS)));
         powerWriteLossRescueLog(ticket,symbol,isBuy,net,peakNet,adverseExtreme,executable,
            (isBuy?(adverseExtreme-executable):(executable-adverseExtreme))/tickSize,0,
            "REBOUND_PHASE_"+IntegerToString(phase));
         GlobalVariableSet(logKey,(double)nowMs);
      }
   }
   if(closedAny)Print("POWERFULL LOSS_RESCUE CLOSED COUNT symbol=",symbol," count=",closedCount);
   return closedAny;
}

// Confirmed market structure: two closed candles on each side of a swing pivot.
// Returns +1 for HH+HL, -1 for LH+LL, 0 when structure is mixed/not confirmed.
int powerConfirmedSwingStructure(string symbol,ENUM_TIMEFRAMES tf){
   MqlRates rates[]; ArraySetAsSeries(rates,true);
   int copied=CopyRates(symbol,tf,1,180,rates);
   // No arbitrary 20-candle history gate; confirmed pivots are validated below.
   double recentHigh=0.0,olderHigh=0.0,recentLow=0.0,olderLow=0.0;
   int highCount=0,lowCount=0;
   // Series index 2 is the newest pivot candidate with two newer and two older
   // closed candles available. Scan toward older bars; first pivot is newest.
   for(int i=2;i<copied-2 && (highCount<2||lowCount<2);i++){
      bool swingHigh=true,swingLow=true;
      for(int k=1;k<=2;k++){
         if(rates[i].high<=rates[i-k].high||rates[i].high<=rates[i+k].high)swingHigh=false;
         if(rates[i].low>=rates[i-k].low||rates[i].low>=rates[i+k].low)swingLow=false;
      }
      if(swingHigh){
         if(highCount==0)recentHigh=rates[i].high;
         else if(highCount==1)olderHigh=rates[i].high;
         highCount++;
      }
      if(swingLow){
         if(lowCount==0)recentLow=rates[i].low;
         else if(lowCount==1)olderLow=rates[i].low;
         lowCount++;
      }
   }
   if(highCount<2||lowCount<2)return 0;
   bool higherHigh=(recentHigh>olderHigh),higherLow=(recentLow>olderLow);
   bool lowerHigh=(recentHigh<olderHigh),lowerLow=(recentLow<olderLow);
   if(higherHigh&&higherLow)return 1;
   if(lowerHigh&&lowerLow)return -1;
   return 0;
}
// Dynamic support/resistance from the newest confirmed swing pivot on a
// closed H1/H4 candle. Levels are recalculated from recent price structure;
// they are zones/confirmation references, never standalone close commands.
bool powerLatestSwingLevels(string symbol,ENUM_TIMEFRAMES tf,double &support,double &resistance,double &lastClose){
   support=0.0;resistance=0.0;lastClose=0.0;
   MqlRates rates[];ArraySetAsSeries(rates,true);
   int copied=CopyRates(symbol,tf,1,100,rates);
   if(copied<12)return false;
   lastClose=rates[0].close;
   bool haveSupport=false,haveResistance=false;
   for(int i=2;i<copied-2&&(!haveSupport||!haveResistance);i++){
      bool swingHigh=true,swingLow=true;
      for(int k=1;k<=2;k++){
         if(rates[i].high<=rates[i-k].high||rates[i].high<=rates[i+k].high)swingHigh=false;
         if(rates[i].low>=rates[i-k].low||rates[i].low>=rates[i+k].low)swingLow=false;
      }
      if(swingHigh&&!haveResistance){resistance=rates[i].high;haveResistance=true;}
      if(swingLow&&!haveSupport){support=rates[i].low;haveSupport=true;}
   }
   return (haveSupport&&haveResistance);
}
int powerCachedConsensusStructure(int index,string symbol){
   if(index<0||index>=ArraySize(powerSymbols))return 0;
   datetime h1Bar=iTime(symbol,PERIOD_H1,0),h4Bar=iTime(symbol,PERIOD_H4,0);
   if(h1Bar<=0||h4Bar<=0)return 0;
   if(powerCachedH1Bar[index]!=h1Bar&&
      (bool)SeriesInfoInteger(symbol,PERIOD_H1,SERIES_SYNCHRONIZED)&&Bars(symbol,PERIOD_H1)>=20){
      powerCachedH1Structure[index]=powerConfirmedSwingStructure(symbol,PERIOD_H1);
      powerCachedH1Bar[index]=h1Bar;
   }
   if(powerCachedH4Bar[index]!=h4Bar&&
      (bool)SeriesInfoInteger(symbol,PERIOD_H4,SERIES_SYNCHRONIZED)&&Bars(symbol,PERIOD_H4)>=20){
      powerCachedH4Structure[index]=powerConfirmedSwingStructure(symbol,PERIOD_H4);
      powerCachedH4Bar[index]=h4Bar;
   }
   if(powerCachedH1Bar[index]!=h1Bar||powerCachedH4Bar[index]!=h4Bar)return 0;
   return (powerCachedH1Structure[index]==powerCachedH4Structure[index]?powerCachedH1Structure[index]:0);
}



bool powerPriceForNetTarget(ulong ticket,double targetNet,double &targetPrice){
   targetPrice=0.0;
   if(ticket==0||!PositionSelectByTicket(ticket))return false;
   string symbol=PositionGetString(POSITION_SYMBOL);
   bool isBuy=((ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE)==POSITION_TYPE_BUY);
   ENUM_ORDER_TYPE orderType=(isBuy?ORDER_TYPE_BUY:ORDER_TYPE_SELL);
   double volume=PositionGetDouble(POSITION_VOLUME);
   double entry=PositionGetDouble(POSITION_PRICE_OPEN);
   MqlTick quote;
   double tickSize=SymbolInfoDouble(symbol,SYMBOL_TRADE_TICK_SIZE);
   int digits=(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS);
   if(volume<=0.0||entry<=0.0||tickSize<=0.0||!SymbolInfoTick(symbol,quote))return false;
   double executable=(isBuy?quote.bid:quote.ask);
   double currentNet=powerProjectedNet(ticket),currentProfit=0.0;
   if(currentNet<=0.0||!OrderCalcProfit(orderType,symbol,volume,entry,executable,currentProfit))return false;
   double requiredProfit=currentProfit+(targetNet-currentNet);
   if(requiredProfit<=0.0){targetPrice=entry;return true;}
   double lowDistance=0.0,highDistance=tickSize,probeProfit=0.0;
   bool bracketed=false;
   for(int i=0;i<48;i++){
      double probePrice=entry+(isBuy?1.0:-1.0)*highDistance;
      if(probePrice<=0.0||!OrderCalcProfit(orderType,symbol,volume,entry,probePrice,probeProfit))return false;
      if(probeProfit>=requiredProfit){bracketed=true;break;}
      highDistance*=2.0;
   }
   if(!bracketed)return false;
   for(int i=0;i<56;i++){
      double mid=(lowDistance+highDistance)*0.5;
      double probePrice=entry+(isBuy?1.0:-1.0)*mid;
      if(!OrderCalcProfit(orderType,symbol,volume,entry,probePrice,probeProfit))return false;
      if(probeProfit>=requiredProfit)highDistance=mid;
      else lowDistance=mid;
   }
   targetPrice=NormalizeDouble(MathRound((entry+(isBuy?1.0:-1.0)*highDistance)/tickSize)*tickSize,digits);
   return (targetPrice>0.0);
}

bool powerManageDynamicTP(int index,ulong ticket,const MqlTick &tick,bool isBuy,double entry,
                          int m15Structure,int h1Structure,int h4Structure,
                          bool hasPreviousTick,double previousBid,double previousAsk){
   if(ticket==0||!PositionSelectByTicket(ticket))return false;
   string symbol=PositionGetString(POSITION_SYMBOL);
   string suffix=IntegerToString((long)ticket);
   int side=(isBuy?1:-1);
   double executable=(isBuy?tick.bid:tick.ask);
   double tickSize=SymbolInfoDouble(symbol,SYMBOL_TRADE_TICK_SIZE);
   double pipSize=(index>=0&&index<ArraySize(powerCfg)&&powerCfg[index].pipSize>0.0?
                   powerCfg[index].pipSize:StandalonePipSize);
   if(executable<=0.0||entry<=0.0||tickSize<=0.0||pipSize<=0.0)return false;

   string peakKey="PW_TP1_PEAK_PRICE_"+suffix;
   if(!GlobalVariableCheck(peakKey))GlobalVariableSet(peakKey,executable);
   double peakPrice=GlobalVariableGet(peakKey);
   if(isBuy?executable>peakPrice:executable<peakPrice){
      peakPrice=executable;
      GlobalVariableSet(peakKey,peakPrice);
   }
   double favourableMove=(isBuy?peakPrice-entry:entry-peakPrice);
   if(favourableMove<=0.0)return false;
   double tp1Price=entry+(isBuy?1.0:-1.0)*favourableMove*0.65;

   string frozenFlagKey="PW_TP2_FROZEN_FLAG_"+suffix;
   string frozenPriceKey="PW_TP2_FROZEN_"+suffix;
   string tp2PriceKey="PW_TP2_PRICE_"+suffix;
   bool tp2Frozen=(GlobalVariableCheck(frozenFlagKey)&&GlobalVariableGet(frozenFlagKey)>=0.5);
   double tp2Price=(tp2Frozen&&GlobalVariableCheck(frozenPriceKey)?
      GlobalVariableGet(frozenPriceKey):executable+(isBuy?1.0:-1.0)*POWERFULL_TP2_TRAIL_PRICE_DISTANCE);
   if(!tp2Frozen){
      GlobalVariableSet(tp2PriceKey,tp2Price);
   }else{
      tp2Price=GlobalVariableGet(frozenPriceKey);
   }

   // TP2 exits only when weakening live M15 momentum and a confirmed
   // H4/H1/M15 structure or dynamic support/resistance failure coincide.
   int liveM15Direction=powerLiveCandleDirection(symbol,PERIOD_M15);
   bool adverseTick=false;
   if(hasPreviousTick){
      adverseTick=(isBuy?tick.bid<previousBid:tick.ask>previousAsk);
   }
   bool momentumWeakening=(liveM15Direction==-side&&adverseTick);
   bool structureChanged=(m15Structure==-side||h1Structure!=side||h4Structure!=side);
   bool dynamicLevelBroken=false;
   double support=0.0,resistance=0.0,lastClose=0.0;
   if(powerLatestSwingLevels(symbol,PERIOD_M15,support,resistance,lastClose)){
      if(isBuy&&support>0.0&&executable<support-tickSize*0.1)dynamicLevelBroken=true;
      if(!isBuy&&resistance>0.0&&executable>resistance+tickSize*0.1)dynamicLevelBroken=true;
   }
   if(powerLatestSwingLevels(symbol,PERIOD_H1,support,resistance,lastClose)){
      if(isBuy&&support>0.0&&executable<support-tickSize*0.1)dynamicLevelBroken=true;
      if(!isBuy&&resistance>0.0&&executable>resistance+tickSize*0.1)dynamicLevelBroken=true;
   }
   if(powerLatestSwingLevels(symbol,PERIOD_H4,support,resistance,lastClose)){
      if(isBuy&&support>0.0&&executable<support-tickSize*0.1)dynamicLevelBroken=true;
      if(!isBuy&&resistance>0.0&&executable>resistance+tickSize*0.1)dynamicLevelBroken=true;
   }
   structureChanged=(structureChanged||dynamicLevelBroken);
   if(tp2Frozen||(momentumWeakening&&structureChanged)){
      if(!tp2Frozen){
         GlobalVariableSet(frozenFlagKey,1.0);
         GlobalVariableSet(frozenPriceKey,tp2Price);
         Print("POWERFULL TP2 FROZEN symbol=",symbol," ticket=",ticket,
            " side=",(isBuy?"BUY":"SELL")," tp2_price=",DoubleToString(tp2Price,(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS)),
            " momentum_weakening=",momentumWeakening," structure_changed=",structureChanged,
            " dynamic_sr_broken=",dynamicLevelBroken);
      }
      Print("POWERFULL TP2 CLOSE REQUEST symbol=",symbol," ticket=",ticket,
         " net=",DoubleToString(powerProjectedNet(ticket),2),
         " reason=LIVE_M15_MOMENTUM_WEAKENING_AND_H4_H1_M15_STRUCTURE_FAILURE");
      if(powerClosePosition(ticket,"TP2_TREND_WEAKENING_MTF_STRUCTURE"))return true;
      return false;
   }

   if(isBuy?executable<=tp1Price:executable>=tp1Price){
      Print("POWERFULL TP1 CLOSE REQUEST symbol=",symbol," ticket=",ticket,
         " side=",(isBuy?"BUY":"SELL")," peak_price=",DoubleToString(peakPrice,(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS)),
         " tp1_price=",DoubleToString(tp1Price,(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS)),
         " retracement=35.0%"," net=",DoubleToString(powerProjectedNet(ticket),2));
      if(powerClosePosition(ticket,"TP1_35_PERCENT_PEAK_RETRACEMENT"))return true;
   }
   return false;
}

void powerManagePositions(int index,const MqlTick &tick,datetime barTime,double candleOpen,
                          bool candleJustChanged,bool hasPreviousTick,double previousBid,double previousAsk){
   if(index<0||index>=ArraySize(powerSymbols))return;
   string symbol=powerSymbols[index];
   double point=SymbolInfoDouble(symbol,SYMBOL_POINT),ts=SymbolInfoDouble(symbol,SYMBOL_TRADE_TICK_SIZE);
   if(point<=0.0||ts<=0.0)return;
   int m15StructureNow=powerConfirmedSwingStructure(symbol,PERIOD_M15);
   int h1StructureNow=powerConfirmedSwingStructure(symbol,PERIOD_H1);
   int h4StructureNow=powerConfirmedSwingStructure(symbol,PERIOD_H4);
   MqlRates liveM15[];ArraySetAsSeries(liveM15,true);
   bool haveM15=(CopyRates(symbol,PERIOD_M15,0,1,liveM15)==1);
   for(int i=PositionsTotal()-1;i>=0;i--){
      ulong ticket=PositionGetTicket(i);
      if(ticket==0||!PositionSelectByTicket(ticket)||PositionGetString(POSITION_SYMBOL)!=symbol||
         (long)PositionGetInteger(POSITION_MAGIC)!=POWERFULL_MAGIC)continue;
      bool isBuy=((ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE)==POSITION_TYPE_BUY);
      double entry=PositionGetDouble(POSITION_PRICE_OPEN);
      double executable=(isBuy?tick.bid:tick.ask);
      string suffix=IntegerToString((long)ticket);
      string modeKey="PW_HMODE_"+suffix;
      string activeKey="PW_TP_ACTIVE_"+suffix;
      bool tpActive=(GlobalVariableCheck(activeKey)&&GlobalVariableGet(activeKey)>=0.5);
      double currentNet=powerProjectedNet(ticket);
      string peakNetKey="PW_PEAK_NET_"+suffix;
      if(!GlobalVariableCheck(peakNetKey))GlobalVariableSet(peakNetKey,MathMax(0.0,currentNet));
      double peakNet=GlobalVariableGet(peakNetKey);
      if(currentNet>peakNet){peakNet=currentNet;GlobalVariableSet(peakNetKey,peakNet);}
      GlobalVariableSet("PW_NET_LIVE_"+suffix,currentNet);

      // Retain the existing broker/hard-loss guard before either virtual TP system.
      int slPts=(isBuy?powerCfg[index].slEntry1Points:powerCfg[index].slEntry2Points);
      double brokerSL=PositionGetDouble(POSITION_SL);
      double legacyHard=(powerCfg[index].usePointStops?slPts*point:powerCfg[index].stopPips*powerCfg[index].pipSize);
      double hard=(brokerSL>0.0?MathAbs(entry-brokerSL):legacyHard);
      double adverse=(isBuy?entry-executable:executable-entry);
      if(hard>0.0&&adverse+point*0.1>=hard){
         Print("POWERFULL HARD LOSS GUARD symbol=",symbol," ticket=",ticket,
            " projected_net=",DoubleToString(currentNet,2)," peak_net_tracked=",DoubleToString(peakNet,2),
            " adverse_price_distance=",DoubleToString(adverse,(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS)),
            " hard_limit=",DoubleToString(hard,(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS)));
         powerClosePosition(ticket,"HARD_LOSS_GUARD");continue;
      }

      // M15 live extreme risk still belongs to LOSS_RESCUE until TP activation.
      string m15EmergencyCloseKey="PW_LR_M15_EXTREME_CLOSE_"+suffix;
      if(!tpActive&&haveM15&&liveM15[0].open>0.0){
         double distancePoints=(isBuy?(liveM15[0].open-liveM15[0].low):
                                      (liveM15[0].high-liveM15[0].open))/point;
         bool against=(isBuy?(tick.bid<liveM15[0].open&&distancePoints>=POWERFULL_M15_RESCUE_EXTREME_POINTS):
                              (tick.bid>liveM15[0].open&&distancePoints>=POWERFULL_M15_RESCUE_EXTREME_POINTS));
         if(against&&!GlobalVariableCheck(m15EmergencyCloseKey)){
            GlobalVariableSet(modeKey,(double)POWERFULL_MODE_LOSS_RESCUE);
            GlobalVariableSet(m15EmergencyCloseKey,1.0);
            Print("POWERFULL LOSS_RESCUE M15 LIVE EXTREME TRIGGER symbol=",symbol,
               " ticket=",ticket," side=",(isBuy?"BUY":"SELL"),
               " distance_points=",DoubleToString(distancePoints,1),
               " threshold_points=",DoubleToString(POWERFULL_M15_RESCUE_EXTREME_POINTS,1),
               " action=LOSS_RESCUE_CLOSE_ONLY_IF_PROJECTED_NET_POSITIVE");
         }
      }

      // Legacy $2-$20 and stepped Profit Lock floors are retired. Remove any
      // persisted floor from an earlier EA so it cannot interfere with TP1/TP2.
      string oldFloorKey="PW_PROFIT_FLOOR_"+suffix;
      if(GlobalVariableCheck(oldFloorKey))GlobalVariableDel(oldFloorKey);

      if(tpActive){
         GlobalVariableSet(modeKey,(double)POWERFULL_MODE_TREND_HOLD);
         powerManageDynamicTP(index,ticket,tick,isBuy,entry,m15StructureNow,h1StructureNow,h4StructureNow,
                              hasPreviousTick,previousBid,previousAsk);
         continue;
      }

      // Until this individual layer reaches +$3 net and H4/H1/M15 confirm the
      // same direction, LOSS_RESCUE retains exclusive management ownership.
      GlobalVariableSet(modeKey,(double)POWERFULL_MODE_LOSS_RESCUE);
   }
   powerManageLossRescue(index,tick,hasPreviousTick,previousBid,previousAsk);
}

void powerUpdateTrailingTPChart(){
   // Per-layer virtual TP1/TP2 chart guides. These lines mirror the exact
   // per-ticket levels used by powerManageDynamicTP; they are not broker TPs.
   string prefix="RAYYAN_DYNAMIC_TP";
   string keepNames[];
   int keepCount=0;
   bool changed=false;
   string chartSymbol=_Symbol;
   int digits=(int)SymbolInfoInteger(chartSymbol,SYMBOL_DIGITS);
   double tickSize=SymbolInfoDouble(chartSymbol,SYMBOL_TRADE_TICK_SIZE);
   if(tickSize<=0.0)tickSize=SymbolInfoDouble(chartSymbol,SYMBOL_POINT);

   // Visible dynamic support/resistance from latest confirmed swing pivots.
   // Closed-bar levels are TP2 confirmation references, never entry filters.
   ENUM_TIMEFRAMES srTfs[3]={PERIOD_M15,PERIOD_H1,PERIOD_H4};
   string srTfNames[3]={"M15","H1","H4"};
   string srKinds[2]={"SUPPORT","RESISTANCE"};
   color srColors[2]={clrDodgerBlue,clrOrangeRed};
   for(int st=0;st<3;st++){
      double srSupport=0.0,srResistance=0.0,srClose=0.0;
      bool srReady=powerLatestSwingLevels(chartSymbol,srTfs[st],srSupport,srResistance,srClose);
      double srPrices[2]={srSupport,srResistance};
      for(int sk=0;sk<2;sk++){
         string srName="RAYYAN_DYNAMIC_SR_"+srTfNames[st]+"_"+srKinds[sk];
         string srLabel=srName+"_LABEL";
         if(!srReady||srPrices[sk]<=0.0){ObjectDelete(0,srName);ObjectDelete(0,srLabel);continue;}
         if(ObjectFind(0,srName)<0)ObjectCreate(0,srName,OBJ_HLINE,0,0,srPrices[sk]);
         ObjectSetDouble(0,srName,OBJPROP_PRICE,srPrices[sk]);
         ObjectSetInteger(0,srName,OBJPROP_COLOR,srColors[sk]);
         ObjectSetInteger(0,srName,OBJPROP_STYLE,(st==0?STYLE_DOT:STYLE_DASH));
         ObjectSetInteger(0,srName,OBJPROP_WIDTH,(st==2?2:1));
         ObjectSetInteger(0,srName,OBJPROP_BACK,true);
         ObjectSetInteger(0,srName,OBJPROP_SELECTABLE,false);
         ObjectSetInteger(0,srName,OBJPROP_HIDDEN,false);
         datetime srTime=iTime(chartSymbol,PERIOD_CURRENT,0);
         if(srTime<=0)srTime=TimeCurrent();
         if(ObjectFind(0,srLabel)<0)ObjectCreate(0,srLabel,OBJ_TEXT,0,srTime,srPrices[sk]);
         ObjectMove(0,srLabel,0,srTime,srPrices[sk]);
         ObjectSetInteger(0,srLabel,OBJPROP_COLOR,srColors[sk]);
         ObjectSetInteger(0,srLabel,OBJPROP_FONTSIZE,8);
         ObjectSetInteger(0,srLabel,OBJPROP_ANCHOR,ANCHOR_LEFT);
         ObjectSetInteger(0,srLabel,OBJPROP_BACK,true);
         ObjectSetInteger(0,srLabel,OBJPROP_SELECTABLE,false);
         ObjectSetInteger(0,srLabel,OBJPROP_HIDDEN,false);
         ObjectSetString(0,srLabel,OBJPROP_TEXT," "+srTfNames[st]+" "+srKinds[sk]+" "+DoubleToString(srPrices[sk],digits));
      }
   }

   // Visible dynamic support/resistance from latest confirmed swing pivots.
   // Closed-bar levels are TP2 confirmation references, never entry filters.
   ENUM_TIMEFRAMES srTfs[3]={PERIOD_M15,PERIOD_H1,PERIOD_H4};
   string srTfNames[3]={"M15","H1","H4"};
   string srKinds[2]={"SUPPORT","RESISTANCE"};
   color srColors[2]={clrDodgerBlue,clrOrangeRed};
   for(int st=0;st<3;st++){
      double srSupport=0.0,srResistance=0.0,srClose=0.0;
      bool srReady=powerLatestSwingLevels(chartSymbol,srTfs[st],srSupport,srResistance,srClose);
      double srPrices[2]={srSupport,srResistance};
      for(int sk=0;sk<2;sk++){
         string srName="RAYYAN_DYNAMIC_SR_"+srTfNames[st]+"_"+srKinds[sk];
         string srLabel=srName+"_LABEL";
         if(!srReady||srPrices[sk]<=0.0){ObjectDelete(0,srName);ObjectDelete(0,srLabel);continue;}
         if(ObjectFind(0,srName)<0)ObjectCreate(0,srName,OBJ_HLINE,0,0,srPrices[sk]);
         ObjectSetDouble(0,srName,OBJPROP_PRICE,srPrices[sk]);
         ObjectSetInteger(0,srName,OBJPROP_COLOR,srColors[sk]);
         ObjectSetInteger(0,srName,OBJPROP_STYLE,(st==0?STYLE_DOT:STYLE_DASH));
         ObjectSetInteger(0,srName,OBJPROP_WIDTH,(st==2?2:1));
         ObjectSetInteger(0,srName,OBJPROP_BACK,true);
         ObjectSetInteger(0,srName,OBJPROP_SELECTABLE,false);
         ObjectSetInteger(0,srName,OBJPROP_HIDDEN,false);
         datetime srTime=iTime(chartSymbol,PERIOD_CURRENT,0);
         if(srTime<=0)srTime=TimeCurrent();
         if(ObjectFind(0,srLabel)<0)ObjectCreate(0,srLabel,OBJ_TEXT,0,srTime,srPrices[sk]);
         ObjectMove(0,srLabel,0,srTime,srPrices[sk]);
         ObjectSetInteger(0,srLabel,OBJPROP_COLOR,srColors[sk]);
         ObjectSetInteger(0,srLabel,OBJPROP_FONTSIZE,8);
         ObjectSetInteger(0,srLabel,OBJPROP_ANCHOR,ANCHOR_LEFT);
         ObjectSetInteger(0,srLabel,OBJPROP_BACK,true);
         ObjectSetInteger(0,srLabel,OBJPROP_SELECTABLE,false);
         ObjectSetInteger(0,srLabel,OBJPROP_HIDDEN,false);
         ObjectSetString(0,srLabel,OBJPROP_TEXT," "+srTfNames[st]+" "+srKinds[sk]+" "+DoubleToString(srPrices[sk],digits));
      }
   }

   for(int i=PositionsTotal()-1;i>=0;i--){
      ulong ticket=PositionGetTicket(i);
      if(ticket==0||!PositionSelectByTicket(ticket))continue;
      if(PositionGetString(POSITION_SYMBOL)!=chartSymbol||
         (long)PositionGetInteger(POSITION_MAGIC)!=POWERFULL_MAGIC)continue;
      string suffix=IntegerToString((long)ticket);
      string activeKey="PW_TP_ACTIVE_"+suffix;
      if(!GlobalVariableCheck(activeKey)||GlobalVariableGet(activeKey)<0.5)continue;
      bool isBuy=((ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE)==POSITION_TYPE_BUY);
      double entry=PositionGetDouble(POSITION_PRICE_OPEN);
      MqlTick quote;
      if(entry<=0.0||tickSize<=0.0||pipSize<=0.0||!SymbolInfoTick(chartSymbol,quote))continue;
      double executable=(isBuy?quote.bid:quote.ask);
      if(executable<=0.0)continue;
      string peakKey="PW_TP1_PEAK_PRICE_"+suffix;
      double peakPrice=(GlobalVariableCheck(peakKey)?GlobalVariableGet(peakKey):entry);
      double favourableMove=(isBuy?peakPrice-entry:entry-peakPrice);
      if(favourableMove<=0.0)continue;
      double tp1Price=entry+(isBuy?1.0:-1.0)*favourableMove*0.65;
      string frozenFlagKey="PW_TP2_FROZEN_FLAG_"+suffix;
      string frozenPriceKey="PW_TP2_FROZEN_"+suffix;
      bool frozen=(GlobalVariableCheck(frozenFlagKey)&&GlobalVariableGet(frozenFlagKey)>=0.5);
      double tp2Price=(frozen&&GlobalVariableCheck(frozenPriceKey)?
         GlobalVariableGet(frozenPriceKey):executable+(isBuy?1.0:-1.0)*POWERFULL_TP2_TRAIL_PRICE_DISTANCE);
      if(!frozen)GlobalVariableSet("PW_TP2_PRICE_"+suffix,tp2Price);

      string tp1Line=prefix+"1_LINE_"+suffix;
      string tp1Label=prefix+"1_LABEL_"+suffix;
      string tp2Line=prefix+"2_LINE_"+suffix;
      string tp2Label=prefix+"2_LABEL_"+suffix;
      string names[4]={tp1Line,tp1Label,tp2Line,tp2Label};
      for(int n=0;n<4;n++){ArrayResize(keepNames,keepCount+1);keepNames[keepCount++]=names[n];}
      double levels[2]={tp1Price,tp2Price};
      string lineNames[2]={tp1Line,tp2Line};
      string labelNames[2]={tp1Label,tp2Label};
      color lineColors[2]={(isBuy?clrLimeGreen:clrTomato),(isBuy?clrDeepSkyBlue:clrOrange)};
      string labels[2]={"TP1 35% RETRACEMENT","TP2 $1.50 PRICE TRAIL"};
      for(int q=0;q<2;q++){
         if(ObjectFind(0,lineNames[q])<0){
            if(!ObjectCreate(0,lineNames[q],OBJ_HLINE,0,0,levels[q])){
               Print("RAYYAN DYNAMIC TP LINE CREATE FAILED ticket=",ticket,
                  " line=",lineNames[q]," error=",GetLastError());
               continue;
            }
            changed=true;
         }
         ObjectSetDouble(0,lineNames[q],OBJPROP_PRICE,levels[q]);
         ObjectSetInteger(0,lineNames[q],OBJPROP_COLOR,lineColors[q]);
         ObjectSetInteger(0,lineNames[q],OBJPROP_STYLE,(q==0?STYLE_DASH:STYLE_DASHDOT));
         ObjectSetInteger(0,lineNames[q],OBJPROP_WIDTH,(q==0?2:1));
         ObjectSetInteger(0,lineNames[q],OBJPROP_BACK,false);
         ObjectSetInteger(0,lineNames[q],OBJPROP_SELECTABLE,false);
         ObjectSetInteger(0,lineNames[q],OBJPROP_SELECTED,false);
         ObjectSetInteger(0,lineNames[q],OBJPROP_HIDDEN,false);
         datetime labelTime=iTime(chartSymbol,PERIOD_CURRENT,0);
         if(labelTime<=0)labelTime=TimeCurrent();
         if(ObjectFind(0,labelNames[q])<0){
            if(ObjectCreate(0,labelNames[q],OBJ_TEXT,0,labelTime,levels[q])){
               ObjectSetInteger(0,labelNames[q],OBJPROP_ANCHOR,ANCHOR_LEFT);
               ObjectSetInteger(0,labelNames[q],OBJPROP_FONTSIZE,8);
               ObjectSetString(0,labelNames[q],OBJPROP_FONT,"Arial");
               ObjectSetInteger(0,labelNames[q],OBJPROP_BACK,false);
               ObjectSetInteger(0,labelNames[q],OBJPROP_SELECTABLE,false);
               ObjectSetInteger(0,labelNames[q],OBJPROP_HIDDEN,false);
               changed=true;
            }
         }
         if(ObjectFind(0,labelNames[q])>=0){
            ObjectMove(0,labelNames[q],0,labelTime,levels[q]);
            ObjectSetInteger(0,labelNames[q],OBJPROP_COLOR,lineColors[q]);
            ObjectSetString(0,labelNames[q],OBJPROP_TEXT,
               " "+labels[q]+" "+(isBuy?"BUY":"SELL")+" #"+suffix+
               (q==0?" | "+DoubleToString(levels[q],digits):
                     " | "+DoubleToString(levels[q],digits)+(frozen?" | FROZEN":"")));
         }
      }
      Print("RAYYAN DYNAMIC TP CHART ticket=",ticket,
         " side=",(isBuy?"BUY":"SELL"),
         " tp1=",DoubleToString(tp1Price,digits),
         " tp2=",DoubleToString(tp2Price,digits),
         " tp2_state=",(frozen?"FROZEN":"TRAILING"));
   }

   // Remove obsolete Profit Lock drawings and stale TP drawings for closed tickets.
   for(int j=ObjectsTotal(0,0,-1)-1;j>=0;j--){
      string objectName=ObjectName(0,j,0,-1);
      bool ours=(StringFind(objectName,prefix)==0||StringFind(objectName,"RAYYAN_PROFIT_LOCK_")==0);
      if(!ours)continue;
      bool keep=false;
      for(int k=0;k<keepCount;k++)if(keepNames[k]==objectName){keep=true;break;}
      if(!keep){if(ObjectDelete(0,objectName))changed=true;}
   }
   if(changed||keepCount>0)ChartRedraw(0);
}

void powerPublishState(int index,string status,string detail,datetime barTime){
   uint nowMs=GetTickCount();
   if(StandaloneD1Mode){
      if(status!=powerLastStatus[index]||detail!=powerLastDetail[index]||powerLastStatePublishMs[index]==0||
         (uint)(nowMs-powerLastStatePublishMs[index])>=POWERFULL_STATUS_INTERVAL_MS){
         Print("D1 STANDALONE ",powerSymbols[index]," status=",status," detail=",detail);
         powerLastStatus[index]=status; powerLastDetail[index]=detail; powerLastStatePublishMs[index]=nowMs;
      }
      return;
   }
   if(!powerAllowGatewayCalls){
      if(StringFind(status,"BLOCKED_")==0&&(status!=powerLastStatus[index]||detail!=powerLastDetail[index])&&
         (powerLastStatePublishMs[index]==0||(uint)(nowMs-powerLastStatePublishMs[index])>=POWERFULL_STATUS_INTERVAL_MS)){
         Print("POWERFULL BLOCK ",powerSymbols[index]," status=",status," detail=",detail);
         powerLastStatus[index]=status; powerLastDetail[index]=detail; powerLastStatePublishMs[index]=nowMs;
      }
      return; // never perform a synchronous HTTP request inside OnTick
   }
   if(powerLastStatePublishMs[index]!=0&&
      (uint)(nowMs-powerLastStatePublishMs[index])<POWERFULL_STATUS_INTERVAL_MS&&
      status==powerLastStatus[index]&&detail==powerLastDetail[index])return;
   // Limit Powerfull status traffic so intermittent gateway latency cannot create
   // a burst of synchronous HTTP calls after the legacy /next queue was serviced.
   if(powerLastGatewayRequestMs!=0&&
      (uint)(nowMs-powerLastGatewayRequestMs)<POWERFULL_GATEWAY_MIN_GAP_MS)return;
   powerLastStatePublishMs[index]=nowMs;
   powerLastStatus[index]=status;
   powerLastDetail[index]=detail;
   string symbol=powerSymbols[index];
   // Publish the actual broker-confirmed POWERFULL order/position so the APK
   // can draw its own entry line. The legacy /state channel intentionally excludes
   // POWERFULL_MAGIC and must remain independent.
   string orderKind="NONE",orderSide="",orderTicket="",orderEntry="0";
   for(int i=PositionsTotal()-1;i>=0;i--){
      ulong ticket=PositionGetTicket(i);
      if(ticket==0)continue;
      if(PositionGetString(POSITION_SYMBOL)!=symbol ||
         (long)PositionGetInteger(POSITION_MAGIC)!=POWERFULL_MAGIC)continue;
      ENUM_POSITION_TYPE side=(ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
      orderKind="POSITION";
      orderSide=(side==POSITION_TYPE_BUY?"BUY":"SELL");
      orderTicket=(string)ticket;
      orderEntry=DoubleToString(PositionGetDouble(POSITION_PRICE_OPEN),
                                (int)SymbolInfoInteger(symbol,SYMBOL_DIGITS));
      break;
   }
   if(orderKind=="NONE"){
      for(int i=OrdersTotal()-1;i>=0;i--){
         ulong ticket=OrderGetTicket(i);
         if(ticket==0)continue;
         if(OrderGetString(ORDER_SYMBOL)!=symbol ||
            (long)OrderGetInteger(ORDER_MAGIC)!=POWERFULL_MAGIC)continue;
         ENUM_ORDER_TYPE type=(ENUM_ORDER_TYPE)OrderGetInteger(ORDER_TYPE);
         if(type!=ORDER_TYPE_BUY_LIMIT&&type!=ORDER_TYPE_SELL_LIMIT&&
            type!=ORDER_TYPE_BUY_STOP&&type!=ORDER_TYPE_SELL_STOP)continue;
         orderKind="PENDING";
         orderSide=(type==ORDER_TYPE_BUY_LIMIT?"BUY_LIMIT":
                    type==ORDER_TYPE_SELL_LIMIT?"SELL_LIMIT":
                    type==ORDER_TYPE_BUY_STOP?"BUY_STOP":"SELL_STOP");
         orderTicket=(string)ticket;
         orderEntry=DoubleToString(OrderGetDouble(ORDER_PRICE_OPEN),
                                   (int)SymbolInfoInteger(symbol,SYMBOL_DIGITS));
         break;
      }
   }
   string path="/power_state?symbol="+urlEncode(symbol)
      +"&status="+urlEncode(status)
      +"&range="+DoubleToString(powerForecastRangePips[index],4)
      +"&low="+DoubleToString(powerProjectedLow[index],(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS))
      +"&high="+DoubleToString(powerProjectedHigh[index],(int)SymbolInfoInteger(symbol,SYMBOL_DIGITS))
      +"&bar="+IntegerToString((long)barTime)
      +"&samples="+IntegerToString(powerHistorySamples[index])
      +"&days="+IntegerToString(powerHistoryDays[index])
      +"&pending="+IntegerToString(powerPendingCount(symbol))
      +"&positions="+IntegerToString(powerPositionCount(symbol))
      +"&orderKind="+urlEncode(orderKind)
      +"&orderSide="+urlEncode(orderSide)
      +"&orderTicket="+urlEncode(orderTicket)
      +"&orderEntry="+urlEncode(orderEntry)
      +"&detail="+urlEncode(detail);
   int closedWins=0,closedLosses=0,closedDeals=0;
   powerClosedDealStats(symbol,closedWins,closedLosses,closedDeals);
   path+="&wins="+IntegerToString(closedWins)+"&losses="+IntegerToString(closedLosses)+
         "&closedDeals="+IntegerToString(closedDeals);
   int code=-1; string body="",diagnostic="";
   bool stateSent=powerGatewayGet(path,code,body,diagnostic,POWERFULL_STATUS_TIMEOUT_MS);
   powerLastGatewayRequestMs=GetTickCount();
   if(!stateSent||code!=200||StringFind(body,"POWER STATE OK")<0){
      if(TimeCurrent()-powerLastDiag>=10){
         powerLastDiag=TimeCurrent();
         Print("POWERFULL STATUS UPLOAD FAILED symbol=",symbol," code=",code," detail=",diagnostic,
               " response=",body);
      }
   }
}

void managePowerfullSymbol(int index){
   if(index<0||index>=ArraySize(powerSymbols)||powerSymbols[index]=="")return;
   uint nowMs=GetTickCount();
   // Timer housekeeping is throttled; OnTick still manages positions at tick frequency.
   if(!powerFastTickOnly&&powerLastManageMs[index]!=0&&
      (uint)(nowMs-powerLastManageMs[index])<25)return;
   powerLastManageMs[index]=nowMs;
   string symbol=powerSymbols[index];
   if(!SymbolSelect(symbol,true)){
      powerPublishState(index,"SYMBOL_UNAVAILABLE","SymbolSelect failed; check broker Market Watch",0);
      return;
   }
   if(powerWeekendCloseDue()){
      powerApplyWeekendClose(symbol);
      powerPublishState(index,"WEEKEND_FLAT",
         "Friday broker-server cutoff reached; closing POWERFULL positions and deleting POWERFULL pending orders",0);
      return;
   }
   MqlTick tick;
   if(!SymbolInfoTick(symbol,tick)||tick.bid<=0.0||tick.ask<tick.bid||tick.time_msc<=0){
      powerPublishState(index,"QUOTE_INVALID","SymbolInfoTick unavailable or invalid",0);
      return;
   }
   long tickAgeMs=(long)TimeCurrent()*1000-tick.time_msc;
   if(tickAgeMs>5000||tickAgeMs< -3000){
      powerPublishState(index,"QUOTE_STALE","MT5 tick age="+IntegerToString((int)tickAgeMs)+
                        " ms; server SL stays active and new actions wait for a fresh tick",0);
      return;
   }
   // This EA services several symbols from one chart's OnTick. Do not rerun
   // history/position management for a symbol if its executable quote did
   // not change; every changed Bid/Ask snapshot still passes immediately.
   double quoteTickSize=SymbolInfoDouble(symbol,SYMBOL_TRADE_TICK_SIZE);
   if(powerLastTickMs[index]>0&&quoteTickSize>0.0&&
      MathAbs(tick.bid-powerLastBid[index])<quoteTickSize*0.1&&
      MathAbs(tick.ask-powerLastAsk[index])<quoteTickSize*0.1)return;
   // Prefer MT5's current M5 candle, but never let missing OHLC history or APK chart
   // freshness block D1. Maintain a fallback candle directly from this symbol's live ticks.
   datetime tickTime=(datetime)(tick.time_msc/1000);
   datetime barTime=iTime(symbol,PERIOD_M5,0);
   if(barTime<=0)barTime=(datetime)(((long)tickTime/300)*300);
   bool candleJustChanged=(powerD1FallbackBar[index]>0&&powerD1FallbackBar[index]!=barTime);
   double candleOpen=iOpen(symbol,PERIOD_M5,0);
   double candleHigh=iHigh(symbol,PERIOD_M5,0);
   double candleLow=iLow(symbol,PERIOD_M5,0);
   if(powerD1FallbackBar[index]!=barTime||powerD1FallbackOpen[index]<=0.0){
      powerD1FallbackBar[index]=barTime;
      powerD1FallbackOpen[index]=(candleOpen>0.0?candleOpen:tick.bid);
      powerD1FallbackHigh[index]=MathMax(tick.bid,(candleHigh>0.0?candleHigh:tick.bid));
      powerD1FallbackLow[index]=MathMin(tick.bid,(candleLow>0.0?candleLow:tick.bid));
      powerD1AskHigh[index]=tick.ask;
      powerD1AskLow[index]=tick.ask;
      powerD1LastCountedTickMs[index]=tick.time_msc;
   }else{
      powerD1FallbackHigh[index]=MathMax(powerD1FallbackHigh[index],tick.bid);
      powerD1FallbackLow[index]=MathMin(powerD1FallbackLow[index],tick.bid);
      powerD1AskHigh[index]=MathMax(powerD1AskHigh[index],tick.ask);
      powerD1AskLow[index]=MathMin(powerD1AskLow[index],tick.ask);
      if(candleHigh>0.0)powerD1FallbackHigh[index]=MathMax(powerD1FallbackHigh[index],candleHigh);
      if(candleLow>0.0)powerD1FallbackLow[index]=MathMin(powerD1FallbackLow[index],candleLow);
      if(candleOpen>0.0)powerD1FallbackOpen[index]=candleOpen;
   }
   if(candleOpen<=0.0)candleOpen=powerD1FallbackOpen[index];
   if(candleHigh<=0.0||candleHigh<candleLow)candleHigh=powerD1FallbackHigh[index];
   else candleHigh=MathMax(candleHigh,powerD1FallbackHigh[index]);
   if(candleLow<=0.0||candleLow>candleHigh)candleLow=powerD1FallbackLow[index];
   else candleLow=MathMin(candleLow,powerD1FallbackLow[index]);
   if(barTime<=0||candleOpen<=0.0||candleHigh<candleLow||candleLow<=0.0){
      // Only impossible live-price data stops entry; a missing chart snapshot does not.
      powerPublishState(index,"D1_TICK_CANDLE_WAIT","Waiting for a valid live tick to seed the current candle",barTime);
      return;
   }
   bool hasPreviousTick=(powerLastTickMs[index]>0);
   double previousBid=powerLastBid[index];
   double previousAsk=powerLastAsk[index];
   powerManagePositions(index,tick,barTime,candleOpen,candleJustChanged,
                         hasPreviousTick,previousBid,previousAsk);
   powerLastBid[index]=tick.bid;
   powerLastAsk[index]=tick.ask;
   powerLastTickMs[index]=tick.time_msc;

   // POWERFULL direct-market entry is evaluated on every fresh MT5 tick.
   // The legacy forecast/pending engine is not used while POWERFULL is enabled.
   bool d1Active=(powerConfigReceivedMs[index]>0&&powerCfg[index].enabled);
   if(d1Active){
      // Entry reads the live M15 candle; the M5 snapshot above remains dedicated to the unchanged position manager.
      MqlRates entryM15Rates[];
      ArraySetAsSeries(entryM15Rates,true);
      if(CopyRates(symbol,PERIOD_M15,0,1,entryM15Rates)==1&&entryM15Rates[0].open>0.0){
         datetime entryM15BarTime=entryM15Rates[0].time;
         double entryM15Open=entryM15Rates[0].open;
         double entryM15High=MathMax(entryM15Rates[0].high,tick.bid);
         double entryM15Low=MathMin(entryM15Rates[0].low,tick.bid);
         powerTryD1ExtremeEntry(index,tick,entryM15BarTime,entryM15Open,entryM15High,entryM15Low,
                                tick.ask,tick.ask,hasPreviousTick,previousBid,previousAsk);
      }else{
         powerPublishState(index,"M15_ENTRY_HISTORY_WAIT",
            "Waiting for current M15 candle OHLC; existing positions continue to be managed",barTime);
      }
   }

   // Only timer cycles perform model/config/order work; OnTick manages positions.
   if(powerFastTickOnly)return;
   // On EA startup, do not interpret the zero-initialized config as an explicit OFF.
   // Wait for the first per-symbol APK/Gateway config before deleting any pending order.
   if(powerConfigReceivedMs[index]==0){
      powerPublishState(index,"CONFIG_WAIT","Waiting for the first SMART AUTO-POWERFULL config; existing pending orders preserved",barTime);
      return;
   }
   if(!powerCfg[index].enabled){
      powerCancelPendingForSymbol(symbol);
      powerPublishState(index,"OFF",powerCfg[index].reason==""?"POWERFULL disabled":powerCfg[index].reason,barTime);
      return;
   }

   // D1 is the primary POWERFULL entry engine. Do not run the legacy candle-history
   // forecast alongside it; cancel old POWERFULL pendings and continue using live MT5 ticks.
   if(d1Active){
      if(!powerCancelPendingForSymbol(symbol)||powerPendingCount(symbol)>0){
         powerPublishState(index,"D1_WAIT_LEGACY_CANCEL","D1 is active; waiting for old POWERFULL pending orders to cancel",barTime);
         return;
      }
      powerPublishState(index,"D1_ACTIVE","POWERFULL M15 entry: current M15 weakening extreme; H4/H1 confirmed structure; max layers="+
         IntegerToString(powerCfg[index].maxLayers),barTime);
      return;
   }

   // POWERFULL is market-entry only. Never activate the legacy ATR/Pending LIMIT planner.
   if(true){
      if(!powerCancelPendingForSymbol(symbol)||powerPendingCount(symbol)>0){
         powerPublishState(index,"LIMIT_OFF_WAIT_CANCEL","Pending LIMIT mode is OFF; waiting for broker cancellation",barTime);
         return;
      }
      powerPublishState(index,d1Active?"D1_ACTIVE":"NO_D1_ENTRY_MODE",
         d1Active?"D1 Human Price Extreme active":"D1 entry engine is OFF",barTime);
      return;
   }

   // Cancel explicitly disabled sides or pending orders that have drifted far from price.
   // A new M5 candle or temporary signal change alone never deletes a pending order.
   if(!powerCancelDisabledPending(symbol,powerCfg[index].buyLimitEnabled,powerCfg[index].sellLimitEnabled)){
      powerPublishState(index,"DISABLED_SIDE_CANCEL_PENDING",
         "A disabled side's pending deletion is awaiting broker confirmation",barTime);
      return;
   }

   bool newBar=(powerSeenBar[index]!=barTime);
   if(newBar){
      powerSeenBar[index]=barTime;
      powerReplans[index]=0;
      powerForecastRangePips[index]=0.0;
      powerProjectedLow[index]=0.0;
      powerProjectedHigh[index]=0.0;
   }
   bool modelDue=newBar||!powerModelGood[index]||powerModelBuiltAtMs[index]==0||
      (uint)(nowMs-powerModelBuiltAtMs[index])>=15*60*1000;
   if(modelDue&&(powerLastModelAttemptMs[index]==0||
      (uint)(nowMs-powerLastModelAttemptMs[index])>=30000)){
      powerLastModelAttemptMs[index]=nowMs;
      if(!powerBuildModel(index)){
         powerPublishState(index,"FORECAST_WAIT","Need at least 3 completed M5 candles for wick/ATR projection; loaded="+
                           IntegerToString(powerHistorySamples[index])+"; existing pending retained",barTime);
         return;
      }
   }
   if(!powerModelGood[index]){
      powerPublishState(index,"MODEL_NOT_READY","Wick/ATR history is not ready; existing pending retained",barTime);
      return;
   }
   // Keep the most recent forecast for order targets. Existing orders are not repriced.
   if(powerForecastRangePips[index]<=0.0)
      powerForecastRangePips[index]=powerBaseRangePips[index];
   powerProjectBounds(index,candleOpen);
   bool placed=false;
   // Simple completed-candle forecast; no tick-reversal filter or final-seconds gate.
   if(powerLastSeedBar[index]!=barTime){
      if(powerCfg[index].buyLimitEnabled&&!powerHasPendingSide(symbol,true))
         placed=powerPlacePendingSide(index,true,barTime,tick,powerProjectedLow[index])||placed;
      if(powerCfg[index].sellLimitEnabled&&!powerHasPendingSide(symbol,false))
         placed=powerPlacePendingSide(index,false,barTime,tick,powerProjectedHigh[index])||placed;
      powerLastSeedBar[index]=barTime;
   }
   int pending=powerPendingCount(symbol);
   int positions=powerPositionCount(symbol);
   string stateDetail="simple average range of "+IntegerToString(powerHistorySamples[index])+
      " completed M5 candles; pending="+IntegerToString(pending)+"; positions="+IntegerToString(positions);
   if(pending>0){
      powerPublishState(index,"PENDING_ACTIVE",stateDetail+"; fixed levels expire at M5 close",barTime);
   }else if(positions>0){
      powerPublishState(index,"POSITION_ACTIVE",stateDetail+"; risk management active",barTime);
   }else if(placed){
      powerPublishState(index,"PENDING_PLACED",stateDetail+"; entry attempted on new M5 bar",barTime);
   }else{
      powerPublishState(index,"ENTRY_ATTEMPTED",stateDetail+"; inspect broker geometry, permissions and return code",barTime);
   }
}

// Build trigger: compile the Open-to-live-extreme BACKUP module on RAYYAN.
