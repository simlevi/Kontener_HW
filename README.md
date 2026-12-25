# Kontener_HW

1. Application overview
Kétrétegű Kubernetes-alkalmazás (`al8pj7` névtér): Nginx frontend reverse proxy, Python Flask backend és külön terhelésgeneráló komponens, kiegészítve HPA-val és `helm/AL8PJ7HW` charttal.

2. Architecture
Kliens → `nginx-frontend` (NodePort `30080`) → `python-backend` (ClusterIP, DNS néven); a `python-load-generator` külön Podként, közvetlenül a backend Service-re küld `/api/compute` kéréseket.

3. Docker image creation
Egyetlen Python image szolgálja ki mindkét módot (`APP_MODE=server` és `APP_MODE=load-generator`); a részletes build-lépések a `python-app/` források mellett dokumentálhatók.

4. Kubernetes deployment
Az erőforrások manifestekből (`namespace.yaml`, ConfigMapek, Deploymentek, `hpa.yaml`) és a `helm/AL8PJ7HW` chartból épülnek fel; a `deploy.sh` jelenleg `kubectl apply` alapú telepítést futtat.

5. Load generation
A `python-load-generator` ConfigMap-paraméterekből (`BACKEND_URL`, `REQUEST_INTERVAL`, `COMPUTE_DURATION`, `CONCURRENT_REQUESTS`) vezérelt terheléssel hajtja meg a backendet, és újraindítással (`rollout restart`) veszi át a módosításokat.

### Test results:

6. Resource management
<img width="832" height="415" alt="image" src="https://github.com/user-attachments/assets/c71f337f-0099-4735-a2ac-578185e1126f" />
A Kubernetes-klaszter node-jainak aktuális CPU- és memóriaterhelése (kubectl top nodes): master 3% CPU / 11% RAM, node-1–node-4 pedig 24–61% CPU / 14–20% RAM.

7. HPA
<img width="945" height="388" alt="image" src="https://github.com/user-attachments/assets/63cb0c97-b9d6-453c-8881-0ec27a901c12" />
A python-backend-hpa részletes konfigurációja és aktuális állapota az al8pj7 névtérben (kubectl describe hpa python-backend-hpa -n al8pj7).

8. Fault tolerance
<img width="1565" height="622" alt="image" src="https://github.com/user-attachments/assets/96db83b8-d283-4911-a39a-3d092aaf5083" />
Backend Pod-törlés és automatikus visszapótlás. A csere-pod 7 mp után 0/1-be állt, majd 10 mp után 1/1-re visszaállt.

<img width="1153" height="368" alt="image" src="https://github.com/user-attachments/assets/dc41bb1a-fd2f-449c-9d6e-d270640d9d25" />
Frontend Pod-törlés és automatikus visszapótlás. A csere-pod 3 másodpercnél ContainerCreating, 4 mp-nél 0/1 Running, 11 mp-nél pedig 1/1 Running állapotban volt.

9. Helm
<img width="945" height="594" alt="image" src="https://github.com/user-attachments/assets/6d974b90-c243-4eaa-960f-73a1664ede0a" />
Helm chart-ellenőrzés és listázás
Az al8pj7 névtérben nincs aktív Helm release, mivel a telepítés kézi kubectl apply parancsokkal történt.

<img width="1576" height="767" alt="image" src="https://github.com/user-attachments/assets/4d149737-30ab-451c-852b-47b1548f08d9" />
A deploy.sh tartalma és a klaszterállapot
A szkript a specifikációtól eltérően nem helm upgrade --install-t futtat, hanem kubectl apply -f parancsokkal alkalmazza a manifesteket, megvárja a rolloutokat, majd kiírja a klaszter állapotát.

### Megjegyzések / eltérések
- HPA `maxReplicas`: `6` (a specifikációban `5` szerepel).
- `nginx-frontend`: `2` replika (a specifikációban `1` szerepel).
- `deploy.sh`: `kubectl apply` alapú, nem `helm upgrade --install`.
- Helm release: az `al8pj7` névtérben nincs aktív release (`helm lint` sikeres).

### 5. Q&A
Kérdések:
1. What is the difference between CPU requests and CPU limits? 
2. What happens when a container tries to consume more CPU than its limit? 
3. What happens when a container exceeds its memory limit? 
4. Why are CPU requests important for HPA? 
5. Which component should consume most of the CPU during the high-load experiment? 

Válaszok:
1. A request a garantált minimális CPU-erőforrás, ami alapján a Kubernetes a megfelelő node-ra ütemezi a Podot. A limit a felső korlát, amennyit a konténer legfeljebb használhat
2. A Kubernetes nem állítja le a konténert, hanem lassítja (throttling), a futás folytatódik, csak visszafogott sebességgel
3. A memória nem „lassítható”, ezért a kernel/Kubernetes leállítja a konténert OOMKilled (Out Of Memory) hibával, és a beállítástól függően újraindítja
4. A HPA a CPU-kihasználtságot a CPU request százalékában számolja (pl. 100m request mellett 200m fogyasztás = 200%), és ez nélkül egyáltalán nem tudja kiszámítani a célzott replikaszámot
5. A python-backend, mivel az /api/compute végponton ez végzi a prímszám-számításos, CPU-igényes műveletet

### 7.3 Q&A
Kérdések:
1.	What is the role of a Deployment? 
2.	What is the role of a ReplicaSet? 
3.	What is the role of a Service? 
4.	Why does deleting a Pod not permanently break the application? 
5.	What happens to the HPA replica count when a Python Pod is deleted? 

Válaszok:
1.	A deklaratív kívánt állapot kezelése. Ő felügyeli a verziókat, a rolling update-eket és a rollbackeket, és a háttérben ReplicaSeteken keresztül tartja fenn a beállított replikaszámot.
2.	Biztosítja, hogy a címkéi (selector) alapján mindig pontosan annyi egészséges Pod fusson, amennyi a kívánt replikaszám
3.	Stabil belső (ClusterIP) vagy külső, node-szintű (NodePort) címet és DNS-nevet ad, és a selectorhoz illeszkedő, éppen futó Podok között osztja el a forgalmat
4.	Mert a ReplicaSet azonnal észleli a hiányzó példányt és új Podot indít helyette, a Service endpoints-listája pedig automatikusan frissül, a frontend így a stabil Service címen keresztül továbbra is eléri a működő példányokat
5.	A HPA célzott replikaszáma a CPU-metrikákból és a beállított minReplicas–maxReplicas korlátokból adódik, nem magától a kézi törléstől. A törölt Podot a ReplicaSet pótolja, a HPA pedig a következő kiértékelési ciklusban az aktuális átlagos CPU terheléshez igazítja a méretezést

