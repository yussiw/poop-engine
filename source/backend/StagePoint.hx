package backend;

// Pontos nomeados do stage: "dad", "bf" e "gf" (campos de data/stages/<stage>.json).
// Cada slot do chart escolhe um ponto (player2Pos, player1Pos ou "pos" em chars);
// sem escolha, valem os padroes de sempre.
class StagePoint {
	public static function get(st:Dynamic, name:String, fallback:String):Array<Float> {
		var key:String = (name == null || name == "") ? fallback : name;
		var dad:Array<Float> = st.dad;
		var bf:Array<Float> = st.bf;
		switch (key) {
			case "bf":
				return [bf[0], bf[1]];
			case "gf":
				if (st.gf != null) {
					var g:Array<Float> = st.gf;
					return [g[0], g[1]];
				}
				return [(dad[0] + bf[0]) / 2, Math.min(dad[1], bf[1])];
			default:
				return [dad[0], dad[1]];
		}
	}
}
