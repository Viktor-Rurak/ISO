&AtServer
Procedure OnCreateAtServer(Cancel, StandardProcessing)
	Report.ПочатокПеріоду = BegOfMonth(CurrentSessionDate());
	Report.КінецьПеріоду = BegOfDay(CurrentSessionDate());
EndProcedure

//=================================
&AtServer
Function СформуватиAtServer(Контрагент, ПочатокПеріоду, КінецьПеріоду)
	// Вставити вміст обробника.
	//{{QUERY_BUILDER_WITH_RESULT_PROCESSING
	// Даний фрагмент побудований конструктором.
	// При повторному використанні конструктора, внесені вручну зміни будуть втрачені!!!

	Template = Reports.ПродажіКомпаніїЗаКонтрагентом.GetTemplate("ПродажіКонтрагенту");
	Query = New Query;
	Query.Text =
		"SELECT
		|	ПродажіКомпанії.Контрагент AS Контрагент,
		|	ПродажіКомпанії.Сума AS Сума,
		|	ПродажіКомпанії.Period AS Period
		|FROM
		|	AccumulationRegister.ПродажіКомпанії AS ПродажіКомпанії
		|WHERE
		|	(ПродажіКомпанії.Контрагент = &Контрагент
		|			OR &Контрагент = VALUE(Catalog.Контрагенти.EmptyRef))
		|	AND ПродажіКомпанії.Period >= &ПочатокПеріоду
		|	AND ПродажіКомпанії.Period <= &КінецьПеріоду
		|
		|ORDER BY
		|	Period";

	Query.SetParameter("Контрагент", Контрагент);
	Query.SetParameter("КінецьПеріоду", ?(ValueIsFilled(КінецьПеріоду), EndOfDay(КінецьПеріоду), Date(3999, 12, 31)));
	Query.SetParameter("ПочатокПеріоду", ПочатокПеріоду);

	QueryResult = Query.Execute();

	HeaderArea = Template.GetArea("Header");
	FooterArea = Template.GetArea("Footer");
	TableHeaderArea = Template.GetArea("TableHeader");
	TableFooterArea = Template.GetArea("TableFooter");
	DetailRecordArea = Template.GetArea("Details");

	Spreadsheet.Clear();
	HeaderArea.Parameters.Організація = AtServer.GetOrganizationName();
	HeaderArea.Parameters.Період = Format(ПочатокПеріоду, "DLF=D") + " - " + Format(КінецьПеріоду, "DLF=D");
	HeaderArea.Parameters.КонтрагентНазва = ?(ValueIsFilled(Контрагент), String(Контрагент), "усі контрагенти");
	Spreadsheet.Put(HeaderArea);
	Spreadsheet.Put(TableHeaderArea);
	Spreadsheet.StartRowAutoGrouping();
	SelectionDetailRecords = QueryResult.Select();

	N = 0;
	Total = 0;
	While SelectionDetailRecords.Next() Do
		N = N + 1;
		Total = Total + SelectionDetailRecords.Сума;
		DetailRecordArea.Parameters.Fill(SelectionDetailRecords);
		DetailRecordArea.Parameters.N = N;
		Spreadsheet.Put(DetailRecordArea, SelectionDetailRecords.Level());
	EndDo;

	Spreadsheet.EndRowAutoGrouping();
	TableFooterArea.Parameters.СумаРазом = Total;
	Spreadsheet.Put(TableFooterArea);
	FooterArea.Parameters.ДатаФормування = CurrentSessionDate();
	Spreadsheet.Put(FooterArea);

	//}}QUERY_BUILDER_WITH_RESULT_PROCESSING
	Return Spreadsheet;
EndFunction

&AtClient
Procedure Сформувати(Command)
	Spreadsheet = СформуватиAtServer(Report.Контрагент, Report.ПочатокПеріоду, Report.КінецьПеріоду);
EndProcedure
//=================================
