// KneeTracker: 50 Hz acquisition on core 1; storage and HTTPS on core 0.
#include <Arduino.h>
#include <Wire.h>
#include <WiFi.h>
#include <WiFiClientSecure.h>
#include <HTTPClient.h>
#include <ArduinoJson.h>
#include <LittleFS.h>
#include <esp_timer.h>
#include <esp_system.h>
#include <time.h>
#include <sys/time.h>
#include "measurement.h"
#if __has_include("secrets.h")
#include "secrets.h"
#else
#include "secrets.example.h" // Builds, but fails closed until configured.
#endif

#ifndef DEBUG
#define DEBUG 0
#endif
#ifndef MOCK_SENSOR_DATA
#define MOCK_SENSOR_DATA 0
#endif
#ifndef DEMO_INSECURE_TLS
#define DEMO_INSECURE_TLS 0
#endif
constexpr uint8_t HEEL_PIN=34, BALL_PIN=35, TOE_PIN=32, MUX=0x70, MPU=0x68;
constexpr unsigned BATCH_SIZE=10, RAM_ROWS=240, INGRESS_ROWS=64;
// 750 ms leaves some network budget for the ~1 s live target; set 1000 for 10-row batches.
constexpr uint32_t BATCH_INTERVAL_MS=750;
struct Batch { uint32_t count=0; Reading rows[BATCH_SIZE]; };
static QueueHandle_t ingress, outbound, acknowledgements;
static Ring<Reading, RAM_ROWS> ram;
static char bootSession[37];
static bool fsReady=false;
static portMUX_TYPE clockMux=portMUX_INITIALIZER_UNLOCKED;
static int64_t epochOffsetMs=0;
static volatile uint32_t sensorErrors=0, droppedRows=0, sampledRows=0, sentRows=0;

void makeUuid(char* output) {
  uint8_t b[16]; esp_fill_random(b, sizeof(b));
  b[6]=(b[6]&0x0f)|0x40; b[8]=(b[8]&0x3f)|0x80;
  snprintf(output,37,"%02x%02x%02x%02x-%02x%02x-%02x%02x-%02x%02x-%02x%02x%02x%02x%02x%02x",
    b[0],b[1],b[2],b[3],b[4],b[5],b[6],b[7],b[8],b[9],b[10],b[11],b[12],b[13],b[14],b[15]);
}
int64_t clockOffset() {
  portENTER_CRITICAL(&clockMux); const auto value=epochOffsetMs; portEXIT_CRITICAL(&clockMux);
  return value;
}
void syncClock() {
  timeval tv; gettimeofday(&tv,nullptr);
  if (tv.tv_sec < 1700000000) return;
  // Freeze a per-boot anchor so retries and pre-NTP readings keep identical timestamps.
  portENTER_CRITICAL(&clockMux);
  if (!epochOffsetMs) epochOffsetMs=int64_t(tv.tv_sec)*1000+tv.tv_usec/1000-esp_timer_get_time()/1000;
  portEXIT_CRITICAL(&clockMux);
}
bool selectMux(uint8_t channel) {
  Wire.beginTransmission(MUX); Wire.write(1U<<channel); return Wire.endTransmission()==0;
}
bool writeRegister(uint8_t reg,uint8_t value) {
  Wire.beginTransmission(MPU); Wire.write(reg); Wire.write(value); return Wire.endTransmission()==0;
}
bool initImu(uint8_t channel) {
  return selectMux(channel) && writeRegister(0x6b,0) && writeRegister(0x1b,0) &&
    writeRegister(0x1c,0) && writeRegister(0x1a,3) && writeRegister(0x19,19);
}
bool readImu(uint8_t channel,Imu& imu) {
  if (!selectMux(channel)) return false;
  Wire.beginTransmission(MPU); Wire.write(0x3b);
  if (Wire.endTransmission(false)!=0) return false;
  if (Wire.requestFrom(MPU,uint8_t(14),true)!=14) return false;
  int16_t raw[7];
  for (auto& n:raw) { const uint8_t hi=Wire.read(),lo=Wire.read(); n=int16_t((hi<<8)|lo); }
  imu={raw[0]/16384.f,raw[1]/16384.f,raw[2]/16384.f,raw[4]/131.f,raw[5]/131.f,raw[6]/131.f};
  return true;
}
void sampler(void*) {
  PitchFilter thighFilter,shankFilter; StepDetector steps;
  TickType_t wake=xTaskGetTickCount(); int64_t previous=esp_timer_get_time(); unsigned divider=0;
  bool ready=initImu(0) && initImu(1);
  for (;;) {
    const int64_t now=esp_timer_get_time();
    const float dt=(now-previous)/1000000.f; previous=now;
    Reading r{}; memcpy(r.session,bootSession,37); r.monoMs=now/1000;
    const int64_t offset=clockOffset(); r.utcMs=offset ? offset+r.monoMs : 0;
#if MOCK_SENSOR_DATA
    // Never enable on a real device ID. Label its registered name "MOCK - bench test".
    const float wave=sin(now/400000.f);
    r.heel=uint16_t(1000+800*wave); r.ball=900; r.toe=600;
    r.thigh={0,0,1,0,0,0}; r.shank={wave*.4f,0,1,0,wave*10,0};
#else
    r.heel=analogRead(HEEL_PIN); r.ball=analogRead(BALL_PIN); r.toe=analogRead(TOE_PIN);
    if (!ready || !readImu(0,r.thigh) || !readImu(1,r.shank)) {
      ++sensorErrors; thighFilter.reset(); shankFilter.reset();
      // Never emit invented neutral IMU values. Retry initialization periodically.
      if (sensorErrors%50==1) { Serial.println("IMU read failed: sample omitted; check mux/wiring"); ready=initImu(0)&&initImu(1); }
      vTaskDelayUntil(&wake,pdMS_TO_TICKS(20)); continue;
    }
#endif
    r.knee_angle=wrapDegrees(shankFilter.update(r.shank,dt)-thighFilter.update(r.thigh,dt));
    r.step_count=steps.update(r.heel,r.ball,r.toe,r.monoMs); ++sampledRows;
#if DEBUG
    Serial.printf("%lld,%u,%u,%u,%.3f,%.3f,%.3f,%.2f,%.2f,%.2f,%.3f,%.3f,%.3f,%.2f,%.2f,%.2f,%.2f,%lu\n",
      r.utcMs,r.heel,r.ball,r.toe,r.thigh.ax,r.thigh.ay,r.thigh.az,r.thigh.gx,r.thigh.gy,r.thigh.gz,
      r.shank.ax,r.shank.ay,r.shank.az,r.shank.gx,r.shank.gy,r.shank.gz,r.knee_angle,(unsigned long)r.step_count);
#endif
    if (++divider==5) { divider=0; if (xQueueSend(ingress,&r,0)!=pdTRUE) ++droppedRows; }
    vTaskDelayUntil(&wake,pdMS_TO_TICKS(20));
  }
}

uint32_t checksum(const Batch& b) {
  const auto* p=reinterpret_cast<const uint8_t*>(&b); uint32_t hash=2166136261u;
  for (size_t i=0;i<sizeof(b);++i) hash=(hash^p[i])*16777619u;
  return hash;
}
struct DiskBatch { uint32_t magic=0x4b4e4531; Batch batch; uint32_t hash; };
String queuePath(uint32_t index) { char p[32]; snprintf(p,sizeof(p),"/q_%010lu.bin",(unsigned long)index); return p; }
// Only the storage task touches LittleFS. Network stalls cannot hold an FS mutex.
void storage(void*) {
  uint32_t nextFile=1; String oldest; bool pending=false; String pendingPath;
  Batch active{}; uint32_t lastStage=millis(),lastReport=0;
  auto scan=[&]() {
    oldest=""; File root=LittleFS.open("/"); File f=root.openNextFile();
    while(f) {
      String path=f.name(); if (!path.startsWith("/")) path="/"+path;
      if (path.startsWith("/q_") && path.endsWith(".bin")) {
        const uint32_t n=strtoul(path.c_str()+3,nullptr,10); nextFile=max(nextFile,n+1);
        if (oldest.isEmpty() || path<oldest) oldest=path;
      }
      f=root.openNextFile();
    }
  };
  if(fsReady) scan();
  auto spill=[&]() -> bool {
    if (!fsReady || ram.size()<BATCH_SIZE || LittleFS.totalBytes()-LittleFS.usedBytes()<sizeof(DiskBatch)+8192) return false;
    DiskBatch disk{}; disk.batch.count=BATCH_SIZE;
    for(unsigned i=0;i<BATCH_SIZE;++i) disk.batch.rows[i]=ram.at(i);
    disk.hash=checksum(disk.batch); String dest=queuePath(nextFile),tmp=dest+".tmp";
    File f=LittleFS.open(tmp,"w"); if(!f) return false;
    const bool ok=f.write(reinterpret_cast<const uint8_t*>(&disk),sizeof(disk))==sizeof(disk);
    f.flush(); f.close();
    if(!ok || !LittleFS.rename(tmp,dest)) return false;
    ++nextFile; ram.pop(BATCH_SIZE); if(oldest.isEmpty()) oldest=dest; return true;
  };
  for(;;) {
    bool ack;
    if(pending && xQueueReceive(acknowledgements,&ack,0)==pdTRUE) {
      if(ack) {
        sentRows+=active.count;
        if(!pendingPath.isEmpty() && fsReady) {
          if(!LittleFS.remove(pendingPath)) Serial.println("Cannot acknowledge spool file; retry will be deduplicated");
          scan();
        }
        pending=false; pendingPath="";
      } else {
        // Keep the exact batch and timestamps for an idempotent retry.
        xQueueSend(outbound,&active,0);
      }
    }
    Reading r;
    while(xQueueReceive(ingress,&r,0)==pdTRUE) {
      if(ram.size()>=RAM_ROWS-BATCH_SIZE) spill();
      if(!ram.push(r)) ++droppedRows; // Finite storage exhaustion is always reported.
    }
    if(!pending && (ram.size()>=BATCH_SIZE || !oldest.isEmpty() || (ram.size() && millis()-lastStage>=BATCH_INTERVAL_MS))) {
      active={}; pendingPath="";
      if(!oldest.isEmpty()) {
        DiskBatch disk{}; File f=LittleFS.open(oldest,"r");
        const bool ok=f && f.size()==sizeof(disk) && f.read(reinterpret_cast<uint8_t*>(&disk),sizeof(disk))==sizeof(disk);
        f.close();
        if(!ok || disk.magic!=0x4b4e4531 || disk.batch.count>BATCH_SIZE || disk.hash!=checksum(disk.batch)) {
          Serial.println("Corrupt spool segment quarantined; inspect LittleFS");
          LittleFS.rename(oldest,oldest+".corrupt"); scan(); continue;
        }
        active=disk.batch; pendingPath=oldest;
      } else {
        active.count=min(unsigned(BATCH_SIZE),ram.size());
        for(unsigned i=0;i<active.count;++i) active.rows[i]=ram.at(i);
        ram.pop(active.count);
      }
      // A pre-NTP sample can be dated only during the same boot.
      bool orphan=false;
      for(unsigned i=0;i<active.count;++i) if(!active.rows[i].utcMs && strcmp(active.rows[i].session,bootSession)!=0) orphan=true;
      if(orphan) {
        Serial.println("Pre-NTP samples from a prior boot quarantined; UTC cannot be recovered");
        if(!pendingPath.isEmpty()) { LittleFS.rename(pendingPath,pendingPath+".undated"); scan(); }
      } else {
        pending=true; xQueueSend(outbound,&active,0); lastStage=millis();
      }
    }
    if(millis()-lastReport>5000) {
      lastReport=millis(); Serial.printf("samples=%lu sent=%lu buffered_ram=%u imu_errors=%lu dropped=%lu disk=%s\n",
        (unsigned long)sampledRows,(unsigned long)sentRows,ram.size(),(unsigned long)sensorErrors,(unsigned long)droppedRows,oldest.c_str());
    }
    vTaskDelay(pdMS_TO_TICKS(5));
  }
}
void addJson(JsonObject obj,const Reading& r) {
  const int64_t ms=r.utcMs ? r.utcMs : clockOffset()+r.monoMs;
  time_t seconds=ms/1000; tm utc; gmtime_r(&seconds,&utc); char date[24],iso[32];
  strftime(date,sizeof(date),"%Y-%m-%dT%H:%M:%S",&utc); snprintf(iso,sizeof(iso),"%s.%03dZ",date,int(ms%1000));
  obj["device_id"]=DEVICE_ID; obj["session_id"]=r.session; obj["device_ts"]=iso;
  obj["heel"]=r.heel; obj["ball"]=r.ball; obj["toe"]=r.toe;
  obj["thigh_ax"]=r.thigh.ax; obj["thigh_ay"]=r.thigh.ay; obj["thigh_az"]=r.thigh.az;
  obj["thigh_gx"]=r.thigh.gx; obj["thigh_gy"]=r.thigh.gy; obj["thigh_gz"]=r.thigh.gz;
  obj["shank_ax"]=r.shank.ax; obj["shank_ay"]=r.shank.ay; obj["shank_az"]=r.shank.az;
  obj["shank_gx"]=r.shank.gx; obj["shank_gy"]=r.shank.gy; obj["shank_gz"]=r.shank.gz;
  obj["knee_angle"]=r.knee_angle; obj["step_count"]=r.step_count;
}
void uploader(void*) {
  WiFi.mode(WIFI_STA); WiFi.setAutoReconnect(true); WiFi.begin(WIFI_SSID,WIFI_PASS);
  configTime(0,0,"pool.ntp.org","time.google.com");
  setenv("TZ","IST-5:30",1); tzset(); // Display only; JSON always uses gmtime_r + Z.
  WiFiClientSecure tls; HTTPClient http; http.setReuse(true); http.setTimeout(4000); http.setConnectTimeout(4000);
#if DEMO_INSECURE_TLS
  Serial.println("WARNING: DEMO_INSECURE_TLS enabled; certificate verification disabled"); tls.setInsecure();
#else
  tls.setCACert(SUPABASE_ROOT_CA);
#endif
  tls.setHandshakeTimeout(5);
  bool httpReady=false; uint32_t connectStart=millis(),lastReconnect=0,backoff=1000;
  Batch batch;
  for(;;) {
    if(WiFi.status()!=WL_CONNECTED) {
      if(httpReady) { http.end(); httpReady=false; }
      if(millis()-connectStart>=10000 && millis()-lastReconnect>=10000) {
        Serial.println("Wi-Fi timed out after 10 s; buffering and retrying hotspot");
        WiFi.disconnect(); WiFi.begin(WIFI_SSID,WIFI_PASS); lastReconnect=millis(); connectStart=millis();
      }
      vTaskDelay(pdMS_TO_TICKS(100)); continue;
    }
    syncClock(); if(!clockOffset()) { vTaskDelay(pdMS_TO_TICKS(100)); continue; }
    if(xQueueReceive(outbound,&batch,pdMS_TO_TICKS(100))!=pdTRUE) continue;
    if(!httpReady) {
      httpReady=http.begin(tls,String(SUPABASE_URL)+"/rest/v1/sensor_readings");
      http.addHeader("apikey",SUPABASE_ANON_KEY);
      http.addHeader("Authorization",String("Bearer ")+SUPABASE_ANON_KEY);
      http.addHeader("Content-Type","application/json"); http.addHeader("Prefer","return=minimal");
    }
    JsonDocument doc; JsonArray array=doc.to<JsonArray>();
    for(unsigned i=0;i<batch.count;++i) addJson(array.add<JsonObject>(),batch.rows[i]);
    String body; serializeJson(doc,body); const int status=httpReady ? http.POST(body) : -1;
    const bool success=status==201;
    if(!success) {
      Serial.printf("Supabase HTTP %d: %s\n",status,http.getString().c_str());
      http.end(); httpReady=false;
      vTaskDelay(pdMS_TO_TICKS(backoff)); backoff=min(backoff*2,uint32_t(10000));
    } else backoff=1000;
    xQueueSend(acknowledgements,&success,portMAX_DELAY);
  }
}
void setup() {
  Serial.begin(115200); makeUuid(bootSession);
#if MOCK_SENSOR_DATA
  Serial.println("MOCK_SENSOR_DATA: bench testing only; NEVER represent this as a real walking session");
  if(!String(DEVICE_ID).startsWith("mock-")) { Serial.println("Mock build requires a mock- device ID"); while(true) delay(1000); }
#endif
  analogReadResolution(12); analogSetAttenuation(ADC_11db);
  pinMode(HEEL_PIN,INPUT); pinMode(BALL_PIN,INPUT); pinMode(TOE_PIN,INPUT);
  Wire.begin(21,22); Wire.setClock(100000); Wire.setTimeOut(5);
  fsReady=LittleFS.begin(false); // NEVER auto-format and destroy queued readings.
  if(!fsReady) Serial.println("LittleFS unavailable: RAM buffering only; provision a filesystem partition");
  ingress=xQueueCreate(INGRESS_ROWS,sizeof(Reading)); outbound=xQueueCreate(1,sizeof(Batch)); acknowledgements=xQueueCreate(1,sizeof(bool));
  if(!ingress || !outbound || !acknowledgements) { Serial.println("Queue allocation failed"); while(true) delay(1000); }
  Serial.printf("Session: %s device: %s\n",bootSession,DEVICE_ID);
  xTaskCreatePinnedToCore(sampler,"sensors",4096,nullptr,3,nullptr,1);
  xTaskCreatePinnedToCore(storage,"storage",8192,nullptr,2,nullptr,0);
  xTaskCreatePinnedToCore(uploader,"upload",12288,nullptr,1,nullptr,0);
}
void loop() { delay(1000); }
