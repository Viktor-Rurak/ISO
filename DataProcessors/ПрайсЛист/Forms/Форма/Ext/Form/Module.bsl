// Вибір файлу, куди зберегти прайс-лист (FileDialog у режимі FileDialogMode.Save)
&AtClient
Procedure ІмяШляхуStartChoice(Item, ChoiceData, StandardProcessing)
	StandardProcessing = False;
	Dialog = New FileDialog(FileDialogMode.Save);
	Dialog.Title = "Куди зберегти прайс-лист";
	Dialog.Filter = "Таблиця Excel (*.xlsx)|*.xlsx";
	Dialog.FullFileName = "Прайс-лист.xlsx";
	Dialog.Show(New NotifyDescription("ШляхВибрано", ThisObject));
EndProcedure

&AtClient
Procedure ШляхВибрано(SelectedFiles, AdditionalParameters) Export
	If SelectedFiles <> Undefined And SelectedFiles.Count() > 0 Then
		Object.ІмяШляху = SelectedFiles[0];
	EndIf;
EndProcedure

&AtServer
Function СформуватиПрайс()
	//{{QUERY_BUILDER_WITH_RESULT_PROCESSING
	// Даний фрагмент побудований конструктором.
	// При повторному використанні конструктора, внесені вручну зміни будуть втрачені!!!
	Template = DataProcessors.ПрайсЛист.GetTemplate("Макет");
	Query = New Query;
	Query.Text =
		"SELECT
		|	Ном.Ref AS Номенклатура,
		|	ISNULL(Роздрібні.Ціна, 0) AS РоздрібнаЦіна,
		|	ISNULL(Гуртові.Ціна, 0) AS ГуртоваЦіна
		|FROM
		|	Catalog.Номенклатура AS Ном
		|		LEFT JOIN InformationRegister.ЦіниНоменклатури.SliceLast(&Дата, ТипЦіни = VALUE(Enum.ТипиЦін.Роздрібні)) AS Роздрібні
		|		ON (Роздрібні.Номенклатура = Ном.Ref)
		|		LEFT JOIN InformationRegister.ЦіниНоменклатури.SliceLast(&Дата, ТипЦіни = VALUE(Enum.ТипиЦін.Гуртові)) AS Гуртові
		|		ON (Гуртові.Номенклатура = Ном.Ref)
		|WHERE
		|	NOT Ном.IsFolder
		|	AND NOT Ном.DeletionMark
		|
		|ORDER BY
		|	Ном.Description";
	Query.SetParameter("Дата", CurrentSessionDate());
	QueryResult = Query.Execute();

	Spreadsheet = New SpreadsheetDocument;
	Area = Template.GetArea("Заголовок");
	Area.Parameters.Дата = Format(CurrentSessionDate(), "DLF=D");
	Area.Parameters.Організація = AtServer.GetOrganizationName();
	Area.Parameters.ПДВ = ?(Object.ЗПДВ, "з ПДВ (20%)", "без ПДВ");
	Spreadsheet.Put(Area);
	Spreadsheet.Put(Template.GetArea("ШапкаТаблиці"));

	Coef = ?(Object.ЗПДВ, 1.2, 1);
	Area = Template.GetArea("Деталі");
	Selection = QueryResult.Select();
	N = 0;
	While Selection.Next() Do
		N = N + 1;
		Area.Parameters.Номер = N;
		Area.Parameters.Номенклатура = Selection.Номенклатура;
		Area.Parameters.РоздрібнаЦіна = Round(Selection.РоздрібнаЦіна * Coef, 2);
		Area.Parameters.ГуртоваЦіна = Round(Selection.ГуртоваЦіна * Coef, 2);
		Spreadsheet.Put(Area);
	EndDo;

	Area = Template.GetArea("Підвал");
	Area.Parameters.Відповідальний = AtServer.GetDefaultStorekeeper();
	Spreadsheet.Put(Area);
	//}}QUERY_BUILDER_WITH_RESULT_PROCESSING
	Return Spreadsheet;
EndFunction

// Файл формується на сервері й передається клієнту через тимчасове сховище
&AtServer
Function ФайлПрайсу()
	TempFile = GetTempFileName("xlsx");
	Прайс.Write(TempFile, SpreadsheetDocumentFileType.XLSX);
	Address = PutToTempStorage(New BinaryData(TempFile), UUID);
	DeleteFiles(TempFile);
	Return Address;
EndFunction

&AtClient
Procedure Вивантажити(Command)
	Прайс = СформуватиПрайс();
	If Not ValueIsFilled(Object.ІмяШляху) Then
		Message("Прайс-лист сформовано. Щоб зберегти його у файл, вкажіть шлях.");
		Return;
	EndIf;
	BeginGetFileFromServer(New NotifyDescription("ФайлЗбережено", ThisObject), ФайлПрайсу(), Object.ІмяШляху);
EndProcedure

&AtClient
Procedure ФайлЗбережено(ReceivedFiles, AdditionalParameters) Export
	Message("Прайс-лист збережено: " + Object.ІмяШляху);
	// аналог RunApp: відкриває файл у програмі за замовчуванням (Excel)
	BeginRunningApplication(New NotifyDescription("ПрограмуЗапущено", ThisObject), """" + Object.ІмяШляху + """");
EndProcedure

&AtClient
Procedure ПрограмуЗапущено(ReturnCode, AdditionalParameters) Export
EndProcedure
