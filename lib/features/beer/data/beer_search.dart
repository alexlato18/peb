/// Búsqueda simple por nombre, tolerante a acentos y mayúsculas.
class BeerSearch {
  BeerSearch._();
  static String normalize(String s) {
    var result=s.toLowerCase();
    const from=['áàâäãå','éèêë','íìîï','óòôöõø','úùûü','ñ','ç','ýÿ','š','ž','ł','ß'];
    const to=['a','e','i','o','u','n','c','y','s','z','l','ss'];
    for (var i=0;i<from.length;i++) {
      for(final ch in from[i].split('')) {result=result.replaceAll(ch,to[i]);}
    }
    return result.replaceAll(RegExp(r'[^a-z0-9]+'),' ').trim();
  }
}
