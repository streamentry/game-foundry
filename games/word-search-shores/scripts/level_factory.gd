extends RefCounted
## Sixty original filled 6x6 letter search grids with three independently
## placed words apiece. Coordinates only assist deterministic tests.
## Generated and verified by tools/levelgen/word-search-shores.py.
const COUNT:int=60
const FIXTURES:Array=[
{"name":"Sunny Coast","size":6,"letters":"AWSUNEFJWIBVADGJBAEHNTCWAWYAIEEANASA","words":["SUN","SAND","WAVE"],"paths":[[2,3,4],[34,27,20,13],[23,17,11,5]]},
{"name":"Night Sky","size":6,"letters":"MCTBMWROAFODAROLRYTGGNPSSAEWUAIGFWCK","words":["MOON","STAR","GLOW"],"paths":[[0,7,14,21],[24,18,12,6],[20,15,10,5]]},
{"name":"Woodland","size":6,"letters":"SNFDGWFAJAPTAMBFRPEOMEALLSENSMNSBDYW","words":["TREE","LEAF","MOSS"],"paths":[[11,16,21,26],[24,18,12,6],[13,19,25,31]]},
{"name":"Morning Cup","size":6,"letters":"MTTECUWREBSELCAGDFRHWWMHIBGBVDPUCWSL","words":["TEA","CUP","WARM"],"paths":[[2,8,14],[32,31,30],[21,14,7,0]]},
{"name":"Little Garden","size":6,"letters":"HSPTKDDEDDSRHEUVRIGDEOTBADOELIETAHAW","words":["SEED","ROOT","BIRD"],"paths":[[1,7,13,19],[16,21,26,31],[23,17,11,5]]},
{"name":"Evening Walk","size":6,"letters":"DJLDLGVKNIARSIHSAVWRETWCFHHNAECVBDEP","words":["PATH","RAIN","WIND"],"paths":[[35,28,21,14],[11,10,9,8],[18,13,8,3]]},
{"name":"Pantry Shelf","size":6,"letters":"FGUACPEBHMQQCGZJUNTGAATSTEZMBHTOPUOS","words":["JAM","SOUP","EGG"],"paths":[[15,21,27],[35,34,33,32],[25,19,13]]},
{"name":"Potting Bench","size":6,"letters":"HEVIHIOXKSEGEAYLILROVVKPFNGOHGJVDNXI","words":["LILY","HOE","HIVE"],"paths":[[17,16,15,14],[0,6,12],[4,3,2,1]]},
{"name":"Cloud Watch","size":6,"letters":"MQKYFGUKTVNJVFSNOWEITSIMLIAHVXMZFNPM","words":["MIST","HAIL","SNOW"],"paths":[[23,22,21,20],[27,26,25,24],[14,15,16,17]]},
{"name":"Station Platform","size":6,"letters":"SZSGKIJSJAJXTTIBOJCRTKUNAOXSEARPBYEE","words":["CAR","BAG","PORT"],"paths":[[18,24,30],[15,9,3],[31,25,19,13]]},
{"name":"Drum Circle","size":6,"letters":"NPRAHTUNNTOZTMFAANTFYEHOJAOBHTSAPPXE","words":["BEAT","HARP","NOTE"],"paths":[[27,21,15,9],[4,3,2,1],[17,23,29,35]]},
{"name":"Coral Cove","size":6,"letters":"OYOARHDIHGQAHRMFWLZOETHIMBAYMAVTYXBS","words":["SAIL","OAR","BAY"],"paths":[[35,29,23,17],[2,3,4],[25,26,27]]},
{"name":"Front Porch","size":6,"letters":"WAFOSRSKEYVZBWACBDIKSEDRTDUQMTDMEZKK","words":["KEY","DESK","SOFA"],"paths":[[7,8,9],[22,21,20,19],[4,3,2,1]]},
{"name":"Barnyard","size":6,"letters":"TTOHMIDEEROSLEWXVVWBEARYOAUHBCZLFJGR","words":["OWL","BEAR","DEER"],"paths":[[24,18,12],[19,20,21,22],[6,7,8,9]]},
{"name":"Comet Trail","size":6,"letters":"JHOWKVIMZJAMSKALSBRMVNKTADOAYYMUNUMU","words":["MARS","NOVA","SKY"],"paths":[[30,24,18,12],[32,26,20,14],[16,22,28]]},
{"name":"Warm Oven","size":6,"letters":"KJXFZEPXIPYEPCLPUFUAQEOJOKQAUASEDREG","words":["PEAR","CAKE","SOUP"],"paths":[[15,21,27,33],[13,19,25,31],[30,24,18,12]]},
{"name":"Clover Patch","size":6,"letters":"RNFIZANYZBOEFVOEZIAMTEGKHOSETLTIHEOH","words":["HOE","HOSE","BEE"],"paths":[[35,34,33],[24,25,26,27],[9,15,21]]},
{"name":"Frost Morning","size":6,"letters":"AABOVWGUSTSISGMBJGKOIGYIKFSEZOLITPUS","words":["MIST","FOG","GUST"],"paths":[[14,20,26,32],[25,19,13],[6,7,8,9]]},
{"name":"Ticket Gate","size":6,"letters":"ZNPMHXVTAXAAGSMUWUANKUBLTTRAMAEGMHKS","words":["TRAM","MAP","GATE"],"paths":[[25,26,27,28],[14,8,2],[12,18,24,30]]},
{"name":"Piano Room","size":6,"letters":"ERWGIDWBMXORCHMURDQANLIAYRDNABJPNWPR","words":["DRUM","HARP","BAND"],"paths":[[17,16,15,14],[13,19,25,31],[29,28,27,26]]},
{"name":"Tide Pool","size":6,"letters":"LZTWHXAKJCTTEAFOMSSOURZARWLAKMFMPLSE","words":["CORAL","MAST","SEAL"],"paths":[[9,15,21,27,33],[29,23,17,11],[18,12,6,0]]},
{"name":"Reading Chair","size":6,"letters":"EHMXRCSCLWRIURRFTHOOAFOSHPZFTSIZOKRW","words":["PORCH","HOUSE","SOFA"],"paths":[[25,19,13,7,1],[24,18,12,6,0],[23,22,21,20]]},
{"name":"Otter Bend","size":6,"letters":"IFFJCYSOLKBGHQKFGJGOOSEFGYNOILLEMACV","words":["GOOSE","CAMEL","LION"],"paths":[[18,19,20,21,22],[34,33,32,31,30],[29,28,27,26]]},
{"name":"Rocket Night","size":6,"letters":"QAUIEBWGSIFZNBDRLGOEUGABVDSTAMANKOXN","words":["NOVA","MARS","DUSK"],"paths":[[12,18,24,30],[29,22,15,8],[14,20,26,32]]},
{"name":"Supper Table","size":6,"letters":"SOERVOGBVKLZAHDEAUBOWLNCILGCAVCHMBYA","words":["OVEN","CAKE","BOWL"],"paths":[[1,8,15,22],[23,16,9,2],[18,19,20,21]]},
{"name":"Hedge Lane","size":6,"letters":"GOITAPSINJMIEWPTOIVFLVOAIXZZLVHSESBI","words":["BLOOM","HIVE","PATIO"],"paths":[[34,28,22,16,10],[30,24,18,12],[5,4,3,2,1]]},
{"name":"Breezy Hill","size":6,"letters":"ICZKMUHLGGUQAORUBNIURCSKLDHSRTHQKMHL","words":["CLOUD","GUST","HAIL"],"paths":[[1,7,13,19,25],[8,15,22,29],[6,12,18,24]]},
{"name":"Road Trip","size":6,"letters":"XHWIWVUERZWDOLETOHNNIARTJKXPYCCAMPVO","words":["HOTEL","CAMP","TRAIN"],"paths":[[17,16,15,14,13],[30,31,32,33],[23,22,21,20,19]]},
{"name":"Choir Loft","size":6,"letters":"ONAIPUEGATSIUAZTETINLGSSNIDMCMFTEMPO","words":["PIANO","STAGE","TEMPO"],"paths":[[4,3,2,1,0],[10,9,8,7,6],[31,32,33,34,35]]},
{"name":"Lagoon Walk","size":6,"letters":"CCRKJKXKENBDYLYFENPUMIAUAEJSCSOBMHHA","words":["KELP","FISH","BEACH"],"paths":[[3,8,13,18],[15,21,27,33],[10,16,22,28,34]]},
{"name":"Lamp Light","size":6,"letters":"RDLGHZHELQOXCYAYUTRVHQSXOXPUEJPLPXOU","words":["HOUSE","PORCH","HALL"],"paths":[[4,10,16,22,28],[30,24,18,12,6],[20,14,8,2]]},
{"name":"Owl Tree","size":6,"letters":"MFDCBNZLRVNATOEZVWMWTKKSOPTZXVJZOZUQ","words":["OTTER","SWAN","WOLF"],"paths":[[32,26,20,14,8],[23,17,11,5],[19,13,7,1]]},
{"name":"Orbit Dawn","size":6,"letters":"FQUHSCKJBVODIDBMFGVVELDJUTDUSKNECAPS","words":["COMET","SPACE","DUSK"],"paths":[[5,10,15,20,25],[35,34,33,32,31],[26,27,28,29]]},
{"name":"Kettle Corner","size":6,"letters":"VRKIERQYTCINLYUCOCSAEMOSSOEBSQQLCXCQ","words":["SAUCE","LEMON","RICE"],"paths":[[24,19,14,9,4],[31,26,21,16,11],[5,10,15,20]]},
{"name":"Honey Hive","size":6,"letters":"QTTJSTNNYNWZXASGIKFLIVOMIPANEUVYDWJN","words":["MINT","PLANT","DAISY"],"paths":[[23,16,9,2],[25,19,13,7,1],[32,26,20,14,8]]},
{"name":"Storm Front","size":6,"letters":"OILOSTCNUCTALKXUOEOARWRHUVCJMEDNIPKP","words":["HEAT","CLOUD","STORM"],"paths":[[23,17,11,5],[6,12,18,24,30],[4,10,16,22,28]]},
{"name":"Hotel Lobby","size":6,"letters":"NFNWIUJTRUPIRQALVXAUAXTCANOWIFELOTKD","words":["TAXI","PLANE","TOUR"],"paths":[[7,14,21,28],[10,15,20,25,30],[33,26,19,12]]},
{"name":"Brass Band","size":6,"letters":"YULZWGVSCZISYKHORNGETONICHKWNZMMUSIC","words":["NOTE","HORN","MUSIC"],"paths":[[22,21,20,19],[14,15,16,17],[31,32,33,34,35]]},
{"name":"Harbor Light","size":6,"letters":"HBEACHRSEALLOIBYADKXGRNZDFOGWJVCOLLI","words":["SEAL","CORAL","BEACH"],"paths":[[7,8,9,10],[31,26,21,16,11],[1,2,3,4,5]]},
{"name":"Hall Mirror","size":6,"letters":"ERZZEQMIIEHZAXURHFRZROONFDESKUBPMALT","words":["DESK","FRAME","LAMP"],"paths":[[25,26,27,28],[24,18,12,6,0],[34,33,32,31]]},
{"name":"Meadow Friends","size":6,"letters":"ESOOGABBJRVDGPZWRUOTNCSMTIBBARELTRUT","words":["TURTLE","RABBIT","GOOSE"],"paths":[[35,34,33,32,31,30],[29,28,27,26,25,24],[4,3,2,1,0]]},
{"name":"Galaxy Shelf","size":6,"letters":"TOYYRJEYXYOQNDATCOABLNKDLIAGEJPDGWTA","words":["GALAXY","PLANET","ROCKET"],"paths":[[32,26,20,14,8,2],[30,24,18,12,6,0],[4,10,16,22,28,34]]},
{"name":"Saucepan Row","size":6,"letters":"MBVKRPUISFEWFHQAUNFACTMYIHNTRJNDAERB","words":["BREAD","PEACH","MUFFIN"],"paths":[[35,34,33,32,31],[5,10,15,20,25],[0,6,12,18,24,30]]},
{"name":"Tulip Border","size":6,"letters":"YEDQRNLORFNQDBENCHREVOLCLXLUWLSEVAEL","words":["BENCH","LEAVES","CLOVER"],"paths":[[13,14,15,16,17],[35,34,33,32,31,30],[23,22,21,20,19,18]]},
{"name":"Foggy Pier","size":6,"letters":"REWOHSEZEERBDPKHOWODOOLFSNKSLSXONUOW","words":["FLOOD","SHOWER","BREEZE"],"paths":[[23,22,21,20,19],[5,4,3,2,1,0],[11,10,9,8,7,6]]},
{"name":"Tram Stop","size":6,"letters":"TWMFPURNIBACAETUORIADKHMNRMDOIHNUIXG","words":["CABIN","ROUTE","TRAIN"],"paths":[[11,10,9,8,7],[17,16,15,14,13],[0,6,12,18,24]]},
{"name":"Violin Hall","size":6,"letters":"YLYRICCHORDCRSZZEVVZTLSSDDLUTSLOOVVY","words":["CELLO","CHORD","LYRIC"],"paths":[[11,16,21,26,31],[6,7,8,9,10],[1,2,3,4,5]]},
{"name":"Pier End","size":6,"letters":"ROHCNAQHUPQKCKBVZRBGHOOAOMYOGHELAHWS","words":["WHALE","SHARK","ANCHOR"],"paths":[[34,33,32,31,30],[35,29,23,17,11],[5,4,3,2,1,0]]},
{"name":"Quiet Hearth","size":6,"letters":"DQBUYASTAIRSDDHENPWRQEJQCHAIRUCLOCKX","words":["STAIRS","CHAIR","CLOCK"],"paths":[[6,7,8,9,10,11],[24,25,26,27,28],[30,31,32,33,34]]},
{"name":"Hare Path","size":6,"letters":"ELTRUTULRNIZXGEBCXHMBMNLHACXANRRGUKC","words":["CAMEL","RABBIT","TURTLE"],"paths":[[35,28,21,14,7],[30,25,20,15,10,5],[5,4,3,2,1,0]]},
{"name":"Planet Hour","size":6,"letters":"TLYXXXLKUQTBGALAXYTEKCORMSPACERZJNMZ","words":["GALAXY","SPACE","ROCKET"],"paths":[[12,13,14,15,16,17],[25,26,27,28,29],[23,22,21,20,19,18]]},
{"name":"Bread Basket","size":6,"letters":"ESEEHCPOKPCSEHIUAMIBDUMMQSCZMIREPPEP","words":["CHEESE","SAUCE","PEPPER"],"paths":[[5,4,3,2,1,0],[11,16,21,26,31],[35,34,33,32,31,30]]},
{"name":"Spade and Hose","size":6,"letters":"REVOLCTVNWQHORCHIDEHKSJGDZTMSBLEAVES","words":["LEAVES","CLOVER","ORCHID"],"paths":[[30,31,32,33,34,35],[5,4,3,2,1,0],[12,13,14,15,16,17]]},
{"name":"Thaw Week","size":6,"letters":"JXMFFBMNWRRALBGEQJUREEKSHZYZBEETEELS","words":["BREEZE","SLEET","FREEZE"],"paths":[[5,10,15,20,25,30],[35,34,33,32,31],[3,9,15,21,27,33]]},
{"name":"Harbor Ferry","size":6,"letters":"BLWBYGRBELRGOESTIBUQPYOOTUFDOHEHCAOC","words":["ROUTE","HOTEL","COACH"],"paths":[[6,12,18,24,30],[29,22,15,8,1],[35,34,33,32,31]]},
{"name":"Sound Check","size":6,"letters":"HOYPLTKNDRREDAOIUQDILOZGGPEHPAIXMCHG","words":["PIANO","MELODY","CHOIR"],"paths":[[25,19,13,7,1],[32,26,20,14,8,2],[33,27,21,15,9]]},
{"name":"Sailing Day","size":6,"letters":"NRINOBOELADJOTEEFFGSGCDCAYNOMTLOBNTW","words":["OCEAN","OYSTER","LAGOON"],"paths":[[27,21,15,9,3],[31,25,19,13,7,1],[30,24,18,12,6,0]]},
{"name":"Key Drawer","size":6,"letters":"LZUGBTCLOCKVBRNHQPCANDLEEXFBATRORRIM","words":["MIRROR","CANDLE","CLOCK"],"paths":[[35,34,33,32,31,30],[18,19,20,21,22,23],[6,7,8,9,10]]},
{"name":"Zoo Morning","size":6,"letters":"HEWEAMPEJSLIFILUADTPTOOXSOMMKIGHORSE","words":["KOALA","HORSE","MOUSE"],"paths":[[28,22,16,10,4],[31,32,33,34,35],[27,21,15,9,3]]},
{"name":"Dusk Watch","size":6,"letters":"DTWMAWGERCXTHNVOPIZAPMIBELDENRGPITPO","words":["PLANET","COMET","ORBIT"],"paths":[[31,25,19,13,7,1],[9,15,21,27,33],[35,29,23,17,11]]}
]
static func make(index:int)->Dictionary:
    var x:Dictionary=FIXTURES[clampi(index,0,COUNT-1)]
    return {"name":x["name"],"size":6,"letters":x["letters"],"words":x["words"].duplicate()}
static func reference_solution(_index:int)->Array:
    return [1,1,1]
static func reference_paths(index:int)->Array:
    return FIXTURES[clampi(index,0,COUNT-1)]["paths"].duplicate(true)
